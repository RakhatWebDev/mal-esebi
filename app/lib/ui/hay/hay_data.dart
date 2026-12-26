import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/hay.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';

/// Animals that are not in the herd any more. They ate the hay too.
final leftProvider = StreamProvider<List<HerdEntry>>(
  (ref) => ref.watch(animalRepositoryProvider).watchLeft(),
);

/// The hay on today's day, one for all screens. Null until the farm is read.
final hayPlanProvider = Provider<HayPlan?>((ref) {
  final config = ref.watch(hayConfigProvider).value;
  final herd = ref.watch(herdProvider).value;
  final left = ref.watch(leftProvider).value;
  final farm = ref.watch(farmProvider).value;
  if (config == null || herd == null || left == null || farm == null) {
    return null;
  }
  return hayPlan(
    config,
    herd: herd,
    left: left,
    settings: farm.settings,
    today: ref.watch(todayProvider),
  );
});
