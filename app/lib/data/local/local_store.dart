import 'package:flutter/foundation.dart';

import '../../domain/models/models.dart';
import '../schema/app_database.dart';
import 'rows.dart';

/// The only way repositories write to the database: [write] saves changed rows
/// together with their [Op]s, or nothing at all.
class LocalStore {
  LocalStore(this.db, {this._now = DateTime.now});

  final AppDatabase db;
  final DateTime Function() _now;

  /// Creates the farm of this phone on the first start.
  ///
  /// Makes no operations: the server creates the same rows itself when the farm
  /// is registered.
  Future<void> ensureFarm({required String name}) => db.transaction(() async {
    if (await db.select(db.syncStates).getSingleOrNull() != null) return;
    final farm = Farm(id: newId(), name: name, createdAt: _instant());
    await db.into(db.farms).insert(farm.toRow());
    await db.into(db.hayConfigs).insert(HayConfig(farmId: farm.id).toRow());
    await db
        .into(db.syncStates)
        .insert(SyncStatesCompanion.insert(deviceId: newId(), farmId: farm.id));
  });

  Future<T> write<T>(Future<T> Function(LocalWrite write) body) =>
      db.transaction(() async {
        final phone = await db.select(db.syncStates).getSingle();
        return body(LocalWrite._(db, phone, _instant()));
      });

  /// Milliseconds, because browsers have no more: instants are compared as text
  /// in SQL, so all of them need the same length.
  DateTime _instant() => DateTime.fromMillisecondsSinceEpoch(
    _now().millisecondsSinceEpoch,
    isUtc: true,
  );
}

/// One transaction of [LocalStore.write].
class LocalWrite {
  LocalWrite._(this._db, this._phone, this.now);

  final AppDatabase _db;
  final SyncState _phone;
  final DateTime now;

  String get farmId => _phone.farmId;
  String? get userId => _phone.userId;

  /// The time for a change of [fields], names as in `field_ts`.
  ///
  /// Later than the values it replaces even if the clock of this phone is
  /// behind: otherwise the server would take the old value for the newer one.
  DateTime timeFor(Iterable<String> fields, Map<String, DateTime> fieldTs) {
    var time = now;
    for (final field in fields) {
      final last = fieldTs[field];
      if (last != null && !time.isAfter(last)) {
        time = last.add(const Duration(milliseconds: 1));
      }
    }
    return time;
  }

  /// The time for [fields] that no person entered on this phone, but a list.
  ///
  /// Just after the values that it replaces, or after the row was made when
  /// there were none. So whatever a person has entered meanwhile on another
  /// phone wins, in whatever order the phones exchange their records.
  DateTime timeBeforePeople(
    Iterable<String> fields,
    Map<String, DateTime> fieldTs,
  ) {
    final replaced = [for (final field in fields) ?fieldTs[field]];
    final last = replaced.isNotEmpty
        ? replaced.reduce((a, b) => a.isAfter(b) ? a : b)
        : fieldTs.values.fold(now, (a, b) => a.isBefore(b) ? a : b);
    return last.add(const Duration(milliseconds: 1));
  }

  /// Whether this animal is an example. Examples stay on this phone, so
  /// nothing is queued for them or their weighings.
  Future<bool> isExample(String animalId) async {
    final a = _db.animals;
    final row =
        await (_db.selectOnly(a)
              ..addColumns([a.isExample])
              ..where(a.id.equals(animalId)))
            .getSingleOrNull();
    return row?.read(a.isExample) ?? false;
  }

  Future<void> queue(
    OpEntity entity,
    String entityId,
    Map<String, dynamic> patch, {
    DateTime? at,
  }) => queueAll(entity, {entityId: patch}, at: at);

  /// Queues one operation for each entry of [patches], a patch by row id.
  Future<void> queueAll(
    OpEntity entity,
    Map<String, Map<String, dynamic>> patches, {
    DateTime? at,
  }) => _db.batch(
    (batch) => batch.insertAll(_db.ops, [
      for (final MapEntry(key: id, value: patch) in patches.entries)
        OpsCompanion.insert(
          opId: newId(),
          entity: entity,
          entityId: id,
          patch: patch,
          clientTs: at ?? now,
          deviceId: _phone.deviceId,
          status: OpStatus.pending,
        ),
    ]),
  );
}

/// What [after] changes in [before], both JSON of the same model. An object in
/// it, such as norms, has only its changed keys: they are merged one by one.
Map<String, dynamic> changedFields(
  Map<String, dynamic> before,
  Map<String, dynamic> after,
) {
  final patch = <String, dynamic>{};
  for (final MapEntry(key: field, :value) in after.entries) {
    switch ((before[field], value)) {
      case (final Map<String, dynamic> old, final Map<String, dynamic> now):
        final changed = changedFields(old, now);
        if (changed.isNotEmpty) patch[field] = changed;
      case (final List<Object?> old, final List<Object?> now):
        if (!listEquals(old, now)) patch[field] = value;
      case (final old, _):
        if (old != value) patch[field] = value;
    }
  }
  return patch;
}

/// The fields of [patch] as `field_ts` names them, e.g. `norms.cow`.
List<String> fieldNames(Map<String, dynamic> patch) => [
  for (final MapEntry(key: field, :value) in patch.entries)
    if (value is Map<String, dynamic>)
      for (final key in value.keys) '$field.$key'
    else
      field,
];
