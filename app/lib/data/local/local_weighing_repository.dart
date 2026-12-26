import 'package:drift/drift.dart';

import '../../domain/models/models.dart';
import '../repositories/animal_repository.dart';
import '../repositories/weighing_repository.dart';
import '../schema/app_database.dart';
import 'local_store.dart';
import 'rows.dart';

class LocalWeighingRepository implements WeighingRepository {
  LocalWeighingRepository(this._store);

  final LocalStore _store;
  AppDatabase get _db => _store.db;

  @override
  Stream<List<Weighing>> watchHistory(String animalId) =>
      (_db.select(_db.weighings)
            ..where((w) => w.animalId.equals(animalId) & w.deletedAt.isNull())
            ..orderBy([
              (w) => OrderingTerm.desc(w.date),
              (w) => OrderingTerm.desc(w.createdAt),
              (w) => OrderingTerm.desc(w.id),
            ]))
          .watch();

  @override
  Stream<List<Weighing>> watchDay(CalendarDate day) {
    final w = _db.weighings;
    final a = _db.animals;
    final query =
        _db.select(w).join([
            innerJoin(a, a.id.equalsExp(w.animalId), useColumns: false),
          ])
          ..where(
            w.date.equalsValue(day) &
                w.deletedAt.isNull() &
                a.deletedAt.isNull() &
                a.leftDate.isNull(),
          )
          ..orderBy([OrderingTerm.desc(w.createdAt), OrderingTerm.desc(w.id)]);
    return query.map((row) => row.readTable(w)).watch();
  }

  @override
  Future<String> add(String animalId, WeighingDraft draft) =>
      _store.write((write) => insertWeighing(_db, write, animalId, draft));

  @override
  Future<void> delete(String id) => _store.write((write) async {
    final deleted =
        await (_db.update(_db.weighings)
              ..where((w) => w.id.equals(id) & w.deletedAt.isNull()))
            .writeReturning(WeighingsCompanion(deletedAt: Value(write.now)));
    if (deleted.isEmpty || await write.isExample(deleted.single.animalId)) {
      return;
    }
    await write.queue(OpEntity.weighings, id, {
      'deleted_at': write.now.toIso8601String(),
    });
  });
}

/// Saves a new weighing as a part of [write].
Future<String> insertWeighing(
  AppDatabase db,
  LocalWrite write,
  String animalId,
  WeighingDraft draft,
) async {
  if (draft.source == WeighingSource.photo && draft.modelVersion == null) {
    // The server would refuse it.
    throw ArgumentError.notNull('modelVersion');
  }
  final weighing = Weighing(
    id: newId(),
    farmId: write.farmId,
    animalId: animalId,
    date: draft.date,
    kg: _checkedKg(draft.kg),
    kgLow: draft.kgLow == null ? null : _checkedKg(draft.kgLow!),
    kgHigh: draft.kgHigh == null ? null : _checkedKg(draft.kgHigh!),
    source: draft.source,
    photoId: draft.photoId,
    measurements: draft.measurements,
    modelVersion: draft.modelVersion,
    createdAt: write.now,
    createdBy: write.userId,
  );
  await db.into(db.weighings).insert(weighing.toRow());
  if (await write.isExample(animalId)) return weighing.id;
  await write.queue(
    OpEntity.weighings,
    weighing.id,
    weighing.toJson()..removeWhere(
      (field, value) => value == null || _setByServer.contains(field),
    ),
  );
  return weighing.id;
}

const _setByServer = {'id', 'farm_id', 'created_by'};

/// Rounded to 0.1 kg like on the server, so both have the same number.
double _checkedKg(double kg) {
  final rounded = kg.isFinite ? (kg * 10).round() / 10 : kg;
  if (rounded > 0 && rounded < Weighing.maxKg) return rounded;
  throw InvalidWeightException(kg);
}
