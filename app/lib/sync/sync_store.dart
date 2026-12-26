import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../data/local/rows.dart';
import '../data/schema/app_database.dart';
import '../domain/models/models.dart';
import 'unsent_changes.dart';

/// The queue of changes and the farm it belongs to.
typedef SyncQueue = ({
  String farmId,

  /// Null until the farm is on the server.
  String? userId,

  /// Changes that wait to be sent.
  int pending,

  /// Changes that the server refused.
  int failed,
});

/// The side of the exchange that works with the database of this phone.
class SyncStore {
  SyncStore(this._db, {this._now = DateTime.now});

  final AppDatabase _db;
  final DateTime Function() _now;

  /// Fits into one request on a very slow network.
  static const _maxBatchSize = 100000;

  /// Emits after every change of the queue, also when the counts are the same.
  Stream<SyncQueue> watchQueue() => _db
      .customSelect(
        'SELECT farm_id, user_id, '
        "(SELECT COUNT(*) FROM ops WHERE status <> 'failed') AS pending, "
        "(SELECT COUNT(*) FROM ops WHERE status = 'failed') AS failed "
        'FROM sync_state',
        readsFrom: {_db.ops, _db.syncStates},
      )
      .map(
        (row) => (
          farmId: row.read<String>('farm_id'),
          userId: row.readNullable<String>('user_id'),
          pending: row.read<int>('pending'),
          failed: row.read<int>('failed'),
        ),
      )
      .watchSingle();

  Stream<List<Op>> watchFailed() =>
      (_db.select(_db.ops)
            ..where((op) => op.status.equalsValue(OpStatus.failed))
            ..orderBy([(op) => OrderingTerm.asc(op.seq)]))
          .watch();

  Future<SyncState> phone() => _db.select(_db.syncStates).getSingle();

  /// The changes to send next, in the order they were made.
  Future<List<Op>> nextBatch() async {
    final waiting =
        await (_db.select(_db.ops)
              ..where((op) => op.status.equalsValue(OpStatus.failed).not())
              ..orderBy([(op) => OrderingTerm.asc(op.seq)])
              ..limit(PushRequest.maxOps))
            .get();
    var size = 0;
    return waiting.takeWhile((op) {
      final isFirst = size == 0;
      size += jsonEncode(op).length;
      return isFirst || size <= _maxBatchSize;
    }).toList();
  }

  /// Forgets the changes that the server has, and keeps the refused ones with
  /// the reason.
  Future<void> saveResults(List<Op> sent, List<OpResult> results) async {
    final byId = {for (final result in results) result.opId: result};
    final accepted = <String>[];
    final refused = <OpResult>[];
    for (final op in sent) {
      final result = byId[op.opId];
      if (result == null) throw FormatException('No result for ${op.opId}');
      if (result.outcome == OpOutcome.rejected) {
        refused.add(result);
      } else {
        accepted.add(op.opId);
      }
    }
    await _db.batch((batch) {
      batch.deleteWhere(_db.ops, (op) => op.opId.isIn(accepted));
      for (final result in refused) {
        batch.update(
          _db.ops,
          _failed(result.error ?? OpErrorCode.invalid),
          where: (op) => op.opId.equals(result.opId),
        );
      }
    });
  }

  /// Marks every change as refused, because the person of [asked] is no longer
  /// in the farm.
  ///
  /// False when the phone is in another farm by now: the changes can go there.
  Future<bool> refuseAll(SyncState asked) => _db.transaction(() async {
    if (!_isSame(asked, await phone())) return false;
    await _db.update(_db.ops).write(_failed(OpErrorCode.forbidden));
    return true;
  });

  OpsCompanion _failed(OpErrorCode error) => OpsCompanion(
    status: const Value(OpStatus.failed),
    error: Value(error.code),
  );

  Future<void> queueFailedAgain() =>
      (_db.update(
        _db.ops,
      )..where((op) => op.status.equalsValue(OpStatus.failed))).write(
        const OpsCompanion(status: Value(OpStatus.pending), error: Value(null)),
      );

  /// Saves [page], the answer to a request made in the state [asked].
  ///
  /// False when the farm of this phone has changed since then. The answer is
  /// dropped, and a new request is needed.
  Future<bool> savePage(SyncState asked, PullResponse page) =>
      _db.transaction(() async {
        if (!_isSame(asked, await phone())) return false;
        final unsent = await _unsentChanges(page);
        await _db.batch(
          (batch) => batch
            ..insertAllOnConflictUpdate(_db.animals, [
              for (final row in page.animals) unsent.animal(row).toRow(),
            ])
            ..insertAllOnConflictUpdate(_db.weighings, [
              for (final row in page.weighings) unsent.weighing(row).toRow(),
            ])
            ..insertAllOnConflictUpdate(_db.photos, [
              for (final row in page.photos) _photoRow(unsent.photo(row)),
            ]),
        );
        if (page.hayConfig case final row?) {
          await _db
              .into(_db.hayConfigs)
              .insertOnConflictUpdate(unsent.hayConfig(row).toRow());
        }
        await _saveFarm(unsent.farm(page.farm));
        await _saveMembers(page.members);
        await _db
            .update(_db.syncStates)
            .write(
              SyncStatesCompanion(
                serverSeq: Value(page.serverSeq),
                lastSyncAt: page.hasMore ? const Value.absent() : Value(_now()),
              ),
            );
        return true;
      });

  bool _isSame(SyncState asked, SyncState phone) =>
      asked.farmId == phone.farmId &&
      asked.userId == phone.userId &&
      asked.serverSeq == phone.serverSeq;

  Future<UnsentChanges> _unsentChanges(PullResponse page) async =>
      UnsentChanges(
        await (_db.select(_db.ops)
              ..where(
                (op) => op.entityId.isIn([
                  page.farm.id,
                  for (final row in page.animals) row.id,
                  for (final row in page.weighings) row.id,
                  for (final row in page.photos) row.id,
                ]),
              )
              ..orderBy([(op) => OrderingTerm.asc(op.seq)]))
            .get(),
      );

  // The farm and its people come with every page. They are written only when
  // they are different, so that the screens do not draw themselves in vain.

  Future<void> _saveFarm(Farm farm) async {
    if (farm == await _db.select(_db.farms).getSingleOrNull()) return;
    await _db.into(_db.farms).insertOnConflictUpdate(farm.toRow());
  }

  Future<void> _saveMembers(List<FarmMember> members) async {
    final before = await _db.select(_db.farmMembers).get();
    if (setEquals(before.toSet(), members.toSet())) return;
    await _db.delete(_db.farmMembers).go();
    await _db.batch(
      (batch) => batch.insertAll(_db.farmMembers, [
        for (final member in members)
          FarmMembersCompanion(
            farmId: Value(member.farmId),
            userId: Value(member.userId),
            role: Value(member.role),
            displayName: Value(member.displayName),
            createdAt: Value(member.createdAt),
          ),
      ]),
    );
  }

  /// Without `localPath`: the server does not know it, so it stays as it is.
  PhotosCompanion _photoRow(Photo photo) => PhotosCompanion(
    id: Value(photo.id),
    farmId: Value(photo.farmId),
    animalId: Value(photo.animalId),
    storagePath: Value(photo.storagePath),
    takenAt: Value(photo.takenAt),
    kind: Value(photo.kind),
    width: Value(photo.width),
    height: Value(photo.height),
    deletedAt: Value(photo.deletedAt),
  );
}
