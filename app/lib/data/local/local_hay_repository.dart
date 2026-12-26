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
  Future<void> setDaysOnHay(int days) async {
    RangeError.checkValueInInterval(days, 0, 366, 'days');
    await _save((hay, _) => hay.copyWith(daysOnHay: days));
  }

  @override
  Future<void> setFeedingFrom(CalendarDate? day) =>
      _save((hay, _) => hay.copyWith(feedingFrom: day));

  @override
  Future<void> setStock(double tonnes) async {
    // The server keeps kilograms.
    final stock = (_notNegative(tonnes) * 1000).round() / 1000;
    await _save(
      (hay, today) => hay.copyWith(stockT: stock, stockDate: today),
      together: const {'stock_t', 'stock_date'},
    );
  }

  @override
  Future<void> setBaleKg(int? kg) async {
    if (kg != null) RangeError.checkValueInInterval(kg, 1, 2000, 'kg');
    await _save((hay, _) => hay.copyWith(baleKg: kg));
  }

  @override
  Future<void> setNorm(AnimalGroup group, double kg) async {
    _notNegative(kg);
    await _save(
      (hay, _) => hay.copyWith(
        norms: HayNorms.fromJson({...hay.norms.toJson(), group.code: kg}),
      ),
    );
  }

  @override
  Future<void> setFrostPercent(int percent) async {
    RangeError.checkValueInInterval(percent, 0, 100, 'percent');
    await _save((hay, _) => hay.copyWith(frostPercent: percent));
  }

  double _notNegative(double value) =>
      value >= 0 && value.isFinite ? value : throw ArgumentError.value(value);

  /// Saves what [change] does, if anything.
  ///
  /// When one of the fields [together] changes, all of them are sent: their
  /// values must win or lose at the same time.
  Future<void> _save(
    HayConfig Function(HayConfig hay, CalendarDate today) change, {
    Set<String> together = const {},
  }) => _store.write((write) async {
    final before = await _db.select(_db.hayConfigs).getSingle();
    final after = change(before, CalendarDate.onFarm(write.now));
    if (after == before) return;
    final json = after.toJson();
    final patch = changedFields(before.toJson(), json);
    if (patch.keys.any(together.contains)) {
      patch.addAll({for (final field in together) field: json[field]});
    }
    final norms = changedFields(before.norms.toJson(), after.norms.toJson());
    if (norms.isNotEmpty) patch['norms'] = norms;
    // Named as in `field_ts`: a norm is `norms.cow`.
    final fields = [
      ...patch.keys.where((field) => field != 'norms'),
      for (final group in norms.keys) 'norms.$group',
    ];
    final at = write.timeFor(fields, before.fieldTs);
    await _db
        .update(_db.hayConfigs)
        .replace(
          after
              .copyWith(
                fieldTs: {
                  ...before.fieldTs,
                  for (final field in fields) field: at,
                },
              )
              .toRow(),
        );
    await write.queue(OpEntity.hayConfig, before.farmId, patch, at: at);
  });
}
