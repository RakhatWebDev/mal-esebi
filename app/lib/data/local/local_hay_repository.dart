import '../../domain/hay_changes.dart';
import '../../domain/models/models.dart';
import '../repositories/hay_repository.dart';
import '../schema/app_database.dart';
import 'local_store.dart';
import 'rows.dart';

class LocalHayRepository implements HayRepository {
  LocalHayRepository(this._store);

  final LocalStore _store;
  AppDatabase get _db => _store.db;

  // A phone has one farm, so there is one row.
  @override
  Stream<HayConfig> watch() => _db.select(_db.hayConfigs).watchSingle();

  @override
  Future<void> setDaysOnHay(int days) =>
      _save((hay, today) => hay.withDaysOnHay(days, today));

  @override
  Future<void> setFeedingFrom(CalendarDate? day, {int? days}) =>
      _save((hay, today) => hay.withFeedingFrom(day, today, days: days));

  @override
  Future<void> setStock(double tonnes) =>
      _save((hay, today) => hay.withStock(tonnes, today));

  @override
  Future<void> setBaleKg(int? kg) => _save((hay, _) => hay.withBaleKg(kg));

  @override
  Future<void> setNorm(AnimalGroup group, double kg) =>
      _save((hay, today) => hay.withNorm(group, kg, today));

  @override
  Future<void> setFrostPercent(int percent) =>
      _save((hay, today) => hay.withFrostPercent(percent, today));

  /// Saves what [change] does, if anything.
  Future<void> _save(
    HayConfig Function(HayConfig hay, CalendarDate today) change,
  ) => _store.write((write) async {
    final before = await _db.select(_db.hayConfigs).getSingle();
    final after = change(before, CalendarDate.onFarm(write.now));
    final json = after.toJson();
    final patch = changedFields(before.toJson(), json);
    if (patch.isEmpty) return;
    // Always sent together: their values must win or lose at the same time.
    const stock = ['stock_t', 'stock_date'];
    if (stock.any(patch.containsKey)) {
      patch.addAll({for (final field in stock) field: json[field]});
    }
    final fields = fieldNames(patch);
    final at = write.timeFor(fields, before.fieldTs);
    final fieldTs = {...before.fieldTs, for (final field in fields) field: at};
    await _db
        .update(_db.hayConfigs)
        .replace(after.copyWith(fieldTs: fieldTs).toRow());
    await write.queue(OpEntity.hayConfig, before.farmId, patch, at: at);
  });
}
