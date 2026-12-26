import '../../domain/hay.dart';
import '../../domain/models/models.dart';
import '../repositories/hay_repository.dart';
import '../schema/app_database.dart';
import 'herd_entries.dart';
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
    await _save((hay, today) => hay.copyWith(stockT: stock, stockDate: today));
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
      fromToday: true,
    );
  }

  @override
  Future<void> setFrostPercent(int percent) async {
    RangeError.checkValueInInterval(percent, 0, 100, 'percent');
    await _save(
      (hay, _) => hay.copyWith(frostPercent: percent),
      fromToday: true,
    );
  }

  double _notNegative(double value) =>
      value >= 0 && value.isFinite ? value : throw ArgumentError.value(value);

  /// Saves what [change] does, if anything.
  ///
  /// A change that acts [fromToday] must not count the hay that was eaten
  /// before anew, so the stock of today is saved first.
  Future<void> _save(
    HayConfig Function(HayConfig hay, CalendarDate today) change, {
    bool fromToday = false,
  }) => _store.write((write) async {
    final today = CalendarDate.onFarm(write.now);
    var hay = await _db.select(_db.hayConfigs).getSingle();
    if (change(hay, today) == hay) return;
    if (fromToday) hay = await _saveStockOfToday(write, hay, today);
    await _saveFields(write, hay, change(hay, today));
  });

  Future<HayConfig> _saveStockOfToday(
    LocalWrite write,
    HayConfig hay,
    CalendarDate today,
  ) async {
    if (eatenDays(hay, today) == null) return hay;
    final farm = await _db.select(_db.farms).getSingle();
    final after = withStockOfToday(
      hay,
      herd: await herdEntries(_db, withWeighings: false).get(),
      left: await leftEntries(_db, withWeighings: false).get(),
      settings: farm.settings,
      today: today,
    );
    // Replaces only the stock from which it is counted, not one that was
    // entered meanwhile on another phone.
    final entered = hay.fieldTs['stock_date'];
    return _saveFields(
      write,
      hay,
      after,
      at: entered?.add(const Duration(milliseconds: 1)),
    );
  }

  /// Without [at] the time is that of [write].
  Future<HayConfig> _saveFields(
    LocalWrite write,
    HayConfig before,
    HayConfig after, {
    DateTime? at,
  }) async {
    final json = after.toJson();
    final patch = changedFields(before.toJson(), json);
    // Always sent together: their values must win or lose at the same time.
    const stock = ['stock_t', 'stock_date'];
    if (stock.any(patch.containsKey)) {
      patch.addAll({for (final field in stock) field: json[field]});
    }
    final norms = changedFields(before.norms.toJson(), after.norms.toJson());
    if (norms.isNotEmpty) patch['norms'] = norms;
    // Named as in `field_ts`: a norm is `norms.cow`.
    final fields = [
      ...patch.keys.where((field) => field != 'norms'),
      for (final group in norms.keys) 'norms.$group',
    ];
    final time = at ?? write.timeFor(fields, before.fieldTs);
    final saved = after.copyWith(
      fieldTs: {...before.fieldTs, for (final field in fields) field: time},
    );
    await _db.update(_db.hayConfigs).replace(saved.toRow());
    await write.queue(OpEntity.hayConfig, before.farmId, patch, at: time);
    return saved;
  }
}
