import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/animal_repository.dart';
import '../../domain/herd.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';

/// What the herd list is narrowed down to.
typedef HerdView = ({HerdFilter filter, String query});

/// Other screens set it before they open the list.
final herdViewProvider = NotifierProvider<HerdViewNotifier, HerdView>(
  HerdViewNotifier.new,
);

class HerdViewNotifier extends Notifier<HerdView> {
  @override
  HerdView build() => (filter: HerdFilter.all, query: '');

  /// Forgets the filter and the search that were there before.
  void show({HerdFilter filter = HerdFilter.all, String query = ''}) =>
      state = (filter: filter, query: query);

  void choose(HerdFilter filter) =>
      state = (filter: filter, query: state.query);

  void search(String query) => state = (filter: state.filter, query: query);
}

/// The rows of the herd list. Empty until the herd is read.
final herdListProvider = Provider<List<HerdEntry>>((ref) {
  final herd = ref.watch(herdProvider).value;
  final farm = ref.watch(farmProvider).value;
  if (herd == null || farm == null) return const [];
  final view = ref.watch(herdViewProvider);
  return filterHerd(
    herd,
    left: ref.watch(leftHerdProvider).value ?? const [],
    today: ref.watch(todayProvider),
    settings: farm.settings,
    filter: view.filter,
    query: view.query,
  );
});
