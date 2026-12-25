import '../../domain/models/models.dart';
import '../repositories/farm_repository.dart';
import '../schema/app_database.dart';
import 'local_store.dart';
import 'rows.dart';

class LocalFarmRepository implements FarmRepository {
  LocalFarmRepository(this._store);

  final LocalStore _store;
  AppDatabase get _db => _store.db;

  // A phone has one farm, so there is one row.
  @override
  Stream<Farm> watch() => _db.select(_db.farms).watchSingle();

  @override
  Stream<List<FarmMember>> watchMembers() =>
      _db.select(_db.farmMembers).watch();

  @override
  Future<void> rename(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(name, 'name');
    await _store.write((write) async {
      final farm = await _db.select(_db.farms).getSingle();
      if (farm.name == trimmed) return;
      await _save(
        write,
        farm,
        farm.copyWith(name: trimmed),
        {'name': trimmed},
        ['name'],
      );
    });
  }

  @override
  Future<void> saveSettings(FarmSettings settings) async {
    final after = settings.toJson();
    for (final MapEntry(key: name, value: months) in after.entries) {
      RangeError.checkValueInInterval(months as int, 0, 600, name);
    }
    await _store.write((write) async {
      final farm = await _db.select(_db.farms).getSingle();
      final changed = changedFields(farm.settings.toJson(), after);
      if (changed.isEmpty) return;
      await _save(
        write,
        farm,
        farm.copyWith(settings: settings),
        {'settings': changed},
        [for (final name in changed.keys) 'settings.$name'],
      );
    });
  }

  Future<void> _save(
    LocalWrite write,
    Farm before,
    Farm after,
    Map<String, dynamic> patch,
    List<String> fields,
  ) async {
    final at = write.timeFor(fields, before.fieldTs);
    await _db
        .update(_db.farms)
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
    await write.queue(OpEntity.farms, before.id, patch, at: at);
  }
}
