import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/groups.dart';
import '../../domain/models/models.dart';
import '../../domain/weight.dart';
import '../../l10n/app_localizations.dart';
import '../animal/weight_texts.dart';
import '../common/animal_row.dart';
import '../common/animal_texts.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';
import '../shell/router.dart';

final _weighedTodayProvider = StreamProvider<List<Weighing>>(
  (ref) =>
      ref.watch(weighingRepositoryProvider).watchDay(ref.watch(todayProvider)),
);

/// Kept for rows that are scrolled away: they would come back without the gain
/// first, and the list would jump when it appears.
final _historyProvider = StreamProvider.family<List<Weighing>, String>(
  (ref, animalId) =>
      ref.watch(weighingRepositoryProvider).watchHistory(animalId),
);

/// Today's weighings, the last one first. A sliver.
class WeighedToday extends ConsumerWidget {
  const WeighedToday({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final herd = {
      for (final animal in ref.watch(herdProvider).value ?? <HerdEntry>[])
        animal.id: animal,
    };
    final weighed = [
      for (final weighing
          in ref.watch(_weighedTodayProvider).value ?? <Weighing>[])
        if (herd[weighing.animalId] case final animal?) (animal, weighing),
    ];
    if (weighed.isEmpty) return const SliverToBoxAdapter();
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 20, bottom: 8),
            child: Semantics(
              header: true,
              child: Text(
                AppLocalizations.of(context).weighedToday(weighed.length),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
        ),
        SliverList.separated(
          itemCount: weighed.length,
          itemBuilder: (_, index) => _Row(weighed[index].$1, weighed[index].$2),
          separatorBuilder: (_, _) => const SizedBox(height: 8),
        ),
      ],
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row(this.animal, this.weighing);

  final HerdEntry animal;
  final Weighing weighing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final group = groupOf(
      animal,
      ref.watch(todayProvider),
      ref.watch(farmProvider).requireValue.settings,
    );
    final history = ref.watch(_historyProvider(animal.id)).value ?? [];
    // The gain is between the two last weighings, so only the last one has it.
    final change = lastWeight(history)?.id == weighing.id
        ? gain(history)
        : null;
    return AnimalRow(
      id: animal.id,
      species: animal.species,
      tag: animal.tag,
      group: l10n.groupSingle(group.code),
      details: [
        animalWeight(l10n, weighing),
        if (change != null) gainText(l10n, change),
      ].join(' · '),
      isExample: animal.isExample,
      onTap: () => context.go(Routes.animal(animal.id)),
    );
  }
}
