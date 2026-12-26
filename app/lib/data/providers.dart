import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'repositories/animal_repository.dart';
import 'repositories/farm_repository.dart';
import 'repositories/hay_repository.dart';
import 'repositories/weighing_repository.dart';
import 'services/farm_membership.dart';
import 'services/lidar_weigh_service.dart';
import 'services/sync_service.dart';

// Screens take data only from these providers. `main.dart` overrides them with
// the real implementations and widget tests with the ones in `fakes/`.

final animalRepositoryProvider = Provider<AnimalRepository>(_notSet);
final weighingRepositoryProvider = Provider<WeighingRepository>(_notSet);
final hayRepositoryProvider = Provider<HayRepository>(_notSet);
final farmRepositoryProvider = Provider<FarmRepository>(_notSet);
final syncServiceProvider = Provider<SyncService>(_notSet);

/// Null when the app was built without a server: then the farm stays on this
/// phone, and screens do not offer to share it.
final farmMembershipProvider = Provider<FarmMembership?>((ref) => null);
final lidarWeighServiceProvider = Provider<LidarWeighService>(_notSet);

Never _notSet(Ref ref) =>
    throw StateError('Override the provider in ProviderScope');
