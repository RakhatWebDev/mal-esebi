import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repositories/animal_repository.dart';
import '../../domain/groups.dart';
import '../../l10n/app_localizations.dart';
import '../common/animal_row.dart';
import '../common/animal_texts.dart';
import '../common/clock.dart';
import '../common/empty_herd.dart';
import '../common/farm_data.dart';
import '../common/labeled_field.dart';
import '../shell/app_page.dart';
import '../shell/router.dart';
import 'herd_filters.dart';
import 'herd_view.dart';

class HerdScreen extends ConsumerWidget {
  const HerdScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final counts = ref.watch(herdCountsProvider);
    final animals = ref.watch(herdListProvider);
    return AppPage(
      title: l10n.tabHerd,
      slivers: [
        if (counts != null)
          if (counts.total == 0)
            const SliverToBoxAdapter(child: EmptyHerd())
          else ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    const _Search(),
                    HerdFilters(counts: counts),
                  ],
                ),
              ),
            ),
            if (animals.isEmpty)
              SliverToBoxAdapter(
                child: Text(
                  l10n.herdNothing,
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              )
            else
              SliverList.separated(
                itemCount: animals.length,
                itemBuilder: (_, index) => _Row(animals[index]),
                separatorBuilder: (_, _) => const SizedBox(height: 8),
              ),
          ],
      ],
    );
  }
}

class _Search extends ConsumerStatefulWidget {
  const _Search();

  @override
  ConsumerState<_Search> createState() => _SearchState();
}

class _SearchState extends ConsumerState<_Search> {
  late final _text = TextEditingController(
    text: ref.read(herdViewProvider).query,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    ref.listen(herdViewProvider, (_, view) {
      if (_text.text != view.query) _text.text = view.query;
    });
    final view = ref.read(herdViewProvider.notifier);
    final hasText = ref.watch(herdViewProvider).query.isNotEmpty;
    return Stack(
      alignment: AlignmentDirectional.bottomEnd,
      children: [
        LabeledField(
          label: l10n.herdSearch,
          child: TextField(
            controller: _text,
            // Tags are numbers; letters can still be pasted.
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.search,
            onChanged: view.search,
            decoration: InputDecoration(
              hintText: l10n.herdSearchHint,
              suffixIcon: hasText ? const SizedBox(width: 48) : null,
            ),
          ),
        ),
        // Not inside the field: a screen reader reads that as one thing.
        if (hasText)
          IconButton(
            tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
            onPressed: () => view.search(''),
            icon: const Icon(Icons.close),
          ),
      ],
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row(this.animal);

  final HerdEntry animal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final settings = ref.watch(farmProvider).requireValue.settings;
    final age = animalAge(
      l10n,
      animal.birthDate,
      approx: animal.birthApprox,
      today: today,
    );
    return AnimalRow(
      id: animal.id,
      species: animal.species,
      tag: animal.tag,
      group: l10n.groupSingle(groupOf(animal, today, settings).code),
      details: [
        // «не указан» alone would not say what is missing.
        animal.birthDate == null ? '${l10n.ageLabel.toLowerCase()} $age' : age,
        switch (animal.lastWeighing) {
          final weighing? => animalWeight(l10n, weighing),
          null => '${l10n.weightLabel.toLowerCase()} ${l10n.weightNone}',
        },
      ].join(' · '),
      isExample: animal.isExample,
      onTap: () => context.go(Routes.animal(animal.id)),
    );
  }
}
