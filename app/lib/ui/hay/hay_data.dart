import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/hay.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';

/// The hay on today's day, one for all screens. Null until the farm is read.
final hayPlanProvider = Provider<HayPlan?>((ref) {
  final config = ref.watch(hayConfigProvider).value;
  final herd = ref.watch(herdProvider).value;
  // Those that left ate the hay too.
  final left = ref.watch(leftHerdProvider).value;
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
