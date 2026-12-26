import 'package:flutter_riverpod/misc.dart';

import '../export/farm_backup.dart';
import '../providers.dart';
import '../remote/auth_client.dart';
import '../repositories/animal_repository.dart';
import '../repositories/farm_repository.dart';
import '../repositories/hay_repository.dart';
import '../repositories/weighing_repository.dart';
import '../schema/app_database.dart';
import '../services/farm_membership.dart';
import 'local_animal_repository.dart';
import 'local_farm_membership.dart';
import 'local_farm_repository.dart';
import 'local_hay_repository.dart';
import 'local_store.dart';
import 'local_weighing_repository.dart';

/// The farm saved on this phone.
///
/// ```dart
/// final farm = await LocalFarm.open(openAppDatabase(), farmName: ...);
/// runApp(ProviderScope(overrides: farm.overrides, child: ...));
/// ```
class LocalFarm {
  LocalFarm._(this._store);

  /// [farmName] is the name of the farm that is created on the first start.
  static Future<LocalFarm> open(
    AppDatabase db, {
    required String farmName,
    DateTime Function() now = DateTime.now,
  }) async {
    final store = LocalStore(db, now: now);
    await store.ensureFarm(name: farmName);
    return LocalFarm._(store);
  }

  final LocalStore _store;

  late final AnimalRepository animals = LocalAnimalRepository(_store);
  late final WeighingRepository weighings = LocalWeighingRepository(_store);
  late final HayRepository hay = LocalHayRepository(_store);
  late final FarmRepository farm = LocalFarmRepository(_store);

  /// Whether the farm has been created on the server or joined by code.
  Future<bool> isOnServer() async =>
      (await _store.db.select(_store.db.syncStates).getSingle()).userId != null;

  /// Joining and creating a farm through the server.
  FarmMembership membership(AuthClient auth) =>
      LocalFarmMembership(_store, auth);

  List<Override> get overrides => [
    animalRepositoryProvider.overrideWithValue(animals),
    weighingRepositoryProvider.overrideWithValue(weighings),
    hayRepositoryProvider.overrideWithValue(hay),
    farmRepositoryProvider.overrideWithValue(farm),
    farmBackupProvider.overrideWithValue(FarmBackup(_store.db)),
  ];
}
