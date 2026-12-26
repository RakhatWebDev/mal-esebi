import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../data/local/rows.dart';
import '../data/schema/app_database.dart';
import '../domain/models/models.dart';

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
  Future<bool> savePage(SyncState asked, PullResponse page) => _db.transaction(
    () async {
      if (!_isSame(asked, await phone())) return false;

      final unsent = await _unsent([
        page.farm.id,
        for (final row in page.animals) row.id,
        for (final row in page.weighings) row.id,
        for (final row in page.photos) row.id,
      ]);
      T merged<T>(
        OpEntity entity,
        String id,
        T row,
        Map<String, dynamic> Function() toJson,
        T Function(Map<String, dynamic> json) fromJson,
      ) {
        final ops = unsent[(entity, id)];
        return ops == null ? row : fromJson(_withChanges(toJson(), ops));
      }

      await _db.batch((batch) {
        batch.insertAllOnConflictUpdate(_db.animals, [
          for (final row in page.animals)
            merged(
              OpEntity.animals,
              row.id,
              row,
              row.toJson,
              Animal.fromJson,
            ).toRow(),
        ]);
        batch.insertAllOnConflictUpdate(_db.weighings, [
          for (final row in page.weighings)
            merged(
              OpEntity.weighings,
              row.id,
              row,
              row.toJson,
              Weighing.fromJson,
            ).toRow(),
        ]);
        batch.insertAllOnConflictUpdate(_db.photos, [
          for (final row in page.photos)
            _photoRow(
              merged(OpEntity.photos, row.id, row, row.toJson, Photo.fromJson),
            ),
        ]);
      });

      // These come with every page, so the screens are woken only by news.
      final farm = merged(
        OpEntity.farms,
        page.farm.id,
        page.farm,
        page.farm.toJson,
        Farm.fromJson,
      );
      if (farm != await _db.select(_db.farms).getSingleOrNull()) {
        await _db.into(_db.farms).insertOnConflictUpdate(farm.toRow());
      }
      final members = await _db.select(_db.farmMembers).get();
      if (!setEquals(members.toSet(), page.members.toSet())) {
        await _db.delete(_db.farmMembers).go();
        await _db.batch(
          (batch) => batch.insertAll(_db.farmMembers, [
            for (final member in page.members) _memberRow(member),
          ]),
        );
      }
      if (page.hayConfig case final row?) {
        final hay = merged(
          OpEntity.hayConfig,
          row.farmId,
          row,
          row.toJson,
          HayConfig.fromJson,
        );
        await _db.into(_db.hayConfigs).insertOnConflictUpdate(hay.toRow());
      }

      await _db
          .update(_db.syncStates)
          .write(
            SyncStatesCompanion(
              serverSeq: Value(page.serverSeq),
              lastSyncAt: page.hasMore ? const Value.absent() : Value(_now()),
            ),
          );
      return true;
    },
  );

  bool _isSame(SyncState asked, SyncState phone) =>
      asked.farmId == phone.farmId &&
      asked.userId == phone.userId &&
      asked.serverSeq == phone.serverSeq;

  Future<Map<(OpEntity, String), List<Op>>> _unsent(List<String> ids) async {
    final ops =
        await (_db.select(_db.ops)
              ..where((op) => op.entityId.isIn(ids))
              ..orderBy([(op) => OrderingTerm.asc(op.seq)]))
            .get();
    final byRow = <(OpEntity, String), List<Op>>{};
    for (final op in ops) {
      (byRow[(op.entity, op.entityId)] ??= []).add(op);
    }
    return byRow;
  }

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
    // The server knows nothing about localPath, so it is left as it is.
  );

  FarmMembersCompanion _memberRow(FarmMember member) => FarmMembersCompanion(
    farmId: Value(member.farmId),
    userId: Value(member.userId),
    role: Value(member.role),
    displayName: Value(member.displayName),
    createdAt: Value(member.createdAt),
  );
}

/// [row] of the server with [ops] of this phone made again over it.
///
/// A changed field gets the later of the two times: the next change on this
/// phone has to win over both values, also when the clock is behind.
Map<String, dynamic> _withChanges(Map<String, dynamic> row, List<Op> ops) {
  final merged = {...row};
  final times = {...?merged['field_ts'] as Map<String, dynamic>?};
  void touch(String field, DateTime at) {
    final last = times[field] as String?;
    if (last == null || at.isAfter(DateTime.parse(last))) {
      times[field] = at.toUtc().toIso8601String();
    }
  }

  for (final op in ops) {
    for (final MapEntry(key: field, :value) in op.patch.entries) {
      if (value is Map<String, dynamic>) {
        // Settings, norms: a patch has only the changed ones.
        merged[field] = {...?merged[field] as Map<String, dynamic>?, ...value};
        for (final name in value.keys) {
          touch('$field.$name', op.clientTs);
        }
      } else {
        merged[field] = value;
        touch(field, op.clientTs);
      }
    }
  }
  return {...merged, 'field_ts': times};
}
