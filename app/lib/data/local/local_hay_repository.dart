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
    await _save('days_on_hay', days, (hay) => hay.copyWith(daysOnHay: days));
  }

  @override
  Future<void> setStock(double tonnes) async {
    // The server keeps one decimal.
    final stock = (_notNegative(tonnes) * 10).round() / 10;
    await _save('stock_t', stock, (hay) => hay.copyWith(stockT: stock));
  }

  @override
  Future<void> setNorm(AnimalGroup group, double kg) async {
    _notNegative(kg);
    await _save(
      'norms.${group.code}',
      kg,
      (hay) => hay.copyWith(
        norms: HayNorms.fromJson({...hay.norms.toJson(), group.code: kg}),
      ),
    );
  }

  double _notNegative(double value) =>
      value >= 0 && value.isFinite ? value : throw ArgumentError.value(value);

  /// [field] is named as in `field_ts`: a norm is `norms.cow`.
  Future<void> _save(
    String field,
    num value,
    HayConfig Function(HayConfig hay) change,
  ) => _store.write((write) async {
    final before = await _db.select(_db.hayConfigs).getSingle();
    final after = change(before);
    if (after == before) return;
    final at = write.timeFor([field], before.fieldTs);
    await _db
        .update(_db.hayConfigs)
        .replace(
          after.copyWith(fieldTs: {...before.fieldTs, field: at}).toRow(),
        );
    final patch = switch (field.split('.')) {
      [final parent, final child] => {
        parent: {child: value},
      },
      _ => {field: value},
    };
    await write.queue(OpEntity.hayConfig, before.farmId, patch, at: at);
  });
}
