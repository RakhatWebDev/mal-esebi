import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repositories/animal_repository.dart';
import '../../domain/groups.dart';
import '../../domain/herd.dart';
import '../../l10n/app_localizations.dart';
import '../animal/leave_row.dart';
import '../common/animal_row.dart';
import '../common/animal_texts.dart';
import '../common/clock.dart';
import '../common/empty_herd.dart';
import '../common/farm_data.dart';
import '../common/labeled_field.dart';
import '../scan/scan_button.dart';
import '../scan/scan_screen.dart';
import '../shell/app_page.dart';
import '../shell/router.dart';
import 'herd_filters.dart';
import 'herd_marks.dart';
import 'herd_view.dart';

class HerdScreen extends ConsumerWidget {
  const HerdScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final counts = ref.watch(herdCountsProvider);
    final animals = ref.watch(herdListProvider);
    final filter = ref.watch(herdViewProvider).filter;
    return AppPage(
      title: l10n.tabHerd,
      slivers: [
        if (counts != null)
          if (counts.total == 0 && counts.left == 0)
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
                    if (filter == HerdFilter.due)
                      _Buttons({
                        l10n.duePlan: Routes.calving,
                        l10n.markMany: Routes.markDue,
                      }),
                    if (filter == HerdFilter.left)
                      _Buttons({
                        l10n.movementTitle: Routes.movement,
                        l10n.markMany: Routes.markLeft,
                      }),
                  ],
                ),
              ),
            ),
            if (counts.total == 0 && filter != HerdFilter.left)
              const SliverToBoxAdapter(child: EmptyHerd())
            else if (animals.isEmpty)
              SliverToBoxAdapter(
                child: Text(
                  counts.expecting == 0 && filter == HerdFilter.due
                      ? l10n.duePlanEmpty
                      : l10n.herdNothing,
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

  Future<void> _scan() async {
    final animal = await scanForAnimal(context);
    if (animal != null && mounted) context.go(Routes.animal(animal.id));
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
          trailing: ScanButton(onPressed: _scan),
          child: TextField(
            controller: _text,
            cursorOpacityAnimates: false,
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
          Padding(
            padding: const EdgeInsetsDirectional.only(
              end: LabeledField.trailingWidth,
            ),
            child: IconButton(
              tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
              onPressed: () => view.search(''),
              icon: const Icon(Icons.close),
            ),
          ),
      ],
    );
  }
}

/// Screens that belong to the chosen filter.
class _Buttons extends StatelessWidget {
  const _Buttons(this.addresses);

  /// By the names of the buttons.
  final Map<String, String> addresses;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        for (final MapEntry(key: name, value: address) in addresses.entries)
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              onPressed: () => context.go(address),
              child: Text(name, textAlign: TextAlign.center),
            ),
          ),
      ],
    ),
  );
}

class _Row extends ConsumerWidget {
  const _Row(this.animal);

  final HerdEntry animal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open() => context.go(Routes.animal(animal.id));
    if (animal.leftDate != null) return LeftRow(animal, onTap: open);
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final settings = ref.watch(farmProvider).requireValue.settings;
    return AnimalRow(
      id: animal.id,
      species: animal.species,
      tag: animal.tag,
      group: l10n.groupSingle(groupOf(animal, today, settings).code),
      details: [
        ...herdMarks(
          l10n,
          animal,
          filter: ref.watch(herdViewProvider).filter,
          today: today,
        ),
        animalDetails(l10n, animal, today: today),
      ].join(' · '),
      isExample: animal.isExample,
      onTap: open,
    );
  }
}
