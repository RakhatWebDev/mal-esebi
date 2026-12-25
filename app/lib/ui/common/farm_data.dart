import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/herd.dart';
import '../../domain/models/models.dart';
import 'clock.dart';

final herdProvider = StreamProvider<List<HerdEntry>>(
  (ref) => ref.watch(animalRepositoryProvider).watchHerd(),
);

final farmProvider = StreamProvider<Farm>(
  (ref) => ref.watch(farmRepositoryProvider).watch(),
);

final hayConfigProvider = StreamProvider<HayConfig>(
  (ref) => ref.watch(hayRepositoryProvider).watch(),
);

/// Null until the herd is read.
final herdCountsProvider = Provider<HerdCounts?>((ref) {
  final herd = ref.watch(herdProvider).value;
  final farm = ref.watch(farmProvider).value;
  if (herd == null || farm == null) return null;
  return countHerd(
    herd,
    today: ref.watch(todayProvider),
    settings: farm.settings,
  );
});
