import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/groups.dart';
import '../../domain/models/models.dart';
import '../../domain/weight.dart';
import '../../l10n/app_localizations.dart';
import '../common/animal_avatar.dart';
import '../common/animal_texts.dart';
import '../common/app_card.dart';
import '../common/clock.dart';
import '../common/confirm_dialog.dart';
import '../common/farm_data.dart';
import '../common/saving.dart';
import '../common/theme.dart';
import '../common/toast.dart';
import '../shell/app_page.dart';
import '../shell/router.dart';
import 'animal_access.dart';
import 'dates.dart';
import 'due_card.dart';
import 'edit_animal_screen.dart';
import 'leave_card.dart';
import 'leave_screen.dart';
import 'no_tag_card.dart';
import 'weight_form.dart';
import 'weight_history.dart';
import 'weight_texts.dart';

final _animalProvider = StreamProvider.autoDispose.family<Animal?, String>(
  (ref, id) => ref.watch(animalRepositoryProvider).watchAnimal(id),
);

final _historyProvider = StreamProvider.autoDispose
    .family<List<Weighing>, String>(
      (ref, id) => ref.watch(weighingRepositoryProvider).watchHistory(id),
    );

class AnimalScreen extends ConsumerWidget {
  const AnimalScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final reading = ref.watch(_animalProvider(id));
    final animal = reading.value;
    final settings = ref.watch(farmProvider).value?.settings;
    final history = ref.watch(_historyProvider(id)).value;
    return AppPage(
      title: animal == null ? '' : l10n.animalTitle(animal.tag),
      backLabel: l10n.animalBackToHerd,
      slivers: [
        if (animal != null && settings != null && history != null)
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                if (!animal.isInHerd) LeaveCard(animal),
                _About(animal, settings),
                if (animal.isInHerd && animal.tagTemp) NoTagCard(animal),
                _AgeAndWeight(animal, history),
                WeightForm(animal, key: ValueKey(animal.id)),
                if (animal.isInHerd &&
                    canGiveBirth(animal, ref.watch(todayProvider), settings))
                  DueCard(animal),
                if (history.isNotEmpty) WeightHistory(history),
                if (_paperLines(l10n, animal) case final lines
                    when lines.isNotEmpty)
                  _Papers(lines),
                OutlinedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => EditAnimalScreen(animal),
                    ),
                  ),
                  child: Text(l10n.animalEdit),
                ),
                if (animal.isInHerd && !animal.tagTemp)
                  OutlinedButton(
                    onPressed: () => openTagScreen(context, animal),
                    child: Text(l10n.tagReplace),
                  ),
                if (animal.isInHerd)
                  Builder(
                    builder: (context) => OutlinedButton(
                      onPressed: () => _leave(context, animal),
                      child: Text(l10n.leaveTitle),
                    ),
                  ),
                if (ref.watch(canDeleteAnimalsProvider))
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(
                        color: AppColors.danger,
                        width: 1.5,
                      ),
                    ),
                    onPressed: () => _delete(context, ref),
                    child: Text(l10n.animalDelete),
                  ),
              ],
            ),
          )
        else if (reading.hasValue && animal == null)
          SliverToBoxAdapter(
            child: Text(
              l10n.herdNothing,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final sure = await confirm(
      context,
      question: l10n.deleteConfirm,
      action: l10n.animalDelete,
    );
    if (!sure || !context.mounted) return;
    await saveOrTell(context, () async {
      await ref.read(animalRepositoryProvider).delete(id);
      if (!context.mounted) return;
      showToast(context, l10n.doneDeleted);
      // Back in the browser must not return to the deleted animal.
      Router.neglect(context, () => context.go(Routes.herd));
    });
  }
}

/// Whether to ask when [animal] is expected to give birth. A month that was
/// marked is always shown, so that it can be corrected.
bool canGiveBirth(Animal animal, CalendarDate today, FarmSettings settings) =>
    animal.dueDate != null ||
    animal.sex == Sex.female &&
        groupOfAnimal(animal, today, settings) != AnimalGroup.calf;

Future<void> _leave(BuildContext context, Animal animal) async {
  final page = Scrollable.of(context);
  final hasLeft = await openLeaveScreen(context, animal);
  // The card that tells about it is at the top, far from the button.
  if (hasLeft && page.mounted) page.position.jumpTo(0);
}

/// The day for the age and the group of [animal]: they do not change any more
/// once it has left.
CalendarDate _ageDay(Animal animal, CalendarDate today) =>
    animal.leftDate ?? today;

/// The drawing, the group, the breed and the parents.
class _About extends ConsumerWidget {
  const _About(this.animal, this.settings);

  final Animal animal;
  final FarmSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final group = groupOfAnimal(
      animal,
      _ageDay(animal, ref.watch(todayProvider)),
      settings,
    );
    final breed =
        animal.breed ??
        (animal.species == Species.cattle ? l10n.breedDefault : null);
    return Row(
      spacing: 14,
      children: [
        AnimalAvatar(id: animal.id, species: animal.species, size: 76),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                [
                  l10n.groupSingle(group.code),
                  // Names of the other groups already tell the sex.
                  if (group case AnimalGroup.calf || AnimalGroup.sheep)
                    l10n.sex(animal.sex.code),
                ].join(' · '),
                style: text.titleMedium,
              ),
              if (breed != null) Text(breed, style: text.bodySmall),
              if (animal.motherTag case final mother?)
                Text(l10n.animalMother(mother), style: text.bodySmall),
              if (animal.sireTag case final sire?)
                Text(l10n.animalSire(sire), style: text.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}

/// What the state registers and the applications for subsidies ask for, as far
/// as it is known.
List<String> _paperLines(AppLocalizations l10n, Animal animal) => [
  if (animal.inzh case final inzh?) '${l10n.fieldInzh}: $inzh',
  if (animal.registeredDate case final date?)
    '${l10n.fieldRegisteredDate}: ${formatDate(date)}',
  if (animal.ibsprNo case final number?) '${l10n.fieldIbsprNo}: $number',
  if (animal.sireNo case final number?) '${l10n.fieldSireNo}: $number',
  if (animal.purchaseDate case final date?)
    '${l10n.importColumn('purchase_date')}: ${formatDate(date)}',
  if (animal.oldTags.isNotEmpty) l10n.animalOldTags(animal.oldTags.join(', ')),
];

class _Papers extends StatelessWidget {
  const _Papers(this.lines);

  final List<String> lines;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [for (final line in lines) Text(line)],
    ),
  );
}

class _AgeAndWeight extends ConsumerWidget {
  const _AgeAndWeight(this.animal, this.history);

  final Animal animal;
  final List<Weighing> history;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final weighing = lastWeight(history);
    final change = gain(history);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Expanded(
                child: _Tile(
                  label: l10n.ageLabel,
                  value: animalAge(
                    l10n,
                    animal.birthDate,
                    approx: animal.birthApprox,
                    today: _ageDay(animal, ref.watch(todayProvider)),
                  ),
                  notes: [
                    switch (animal.birthDate) {
                      null => l10n.bornUnknown,
                      _ when animal.birthApprox => l10n.bornApprox,
                      final date => l10n.bornOn(formatDate(date)),
                    },
                  ],
                ),
              ),
              Expanded(
                child: _Tile(
                  label: l10n.weightLabel,
                  value: weighing == null
                      ? l10n.weightNone
                      : weightKg(l10n, weighing),
                  notes: [
                    if (weighing != null) ...[
                      ?weightRange(l10n, weighing),
                      weightOrigin(l10n, weighing),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (change != null)
          Text(
            gainText(l10n, change),
            style: Theme.of(context).textTheme.labelLarge!.copyWith(
              color: change.kg < 0 ? AppColors.danger : AppColors.accent,
            ),
          ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.value, required this.notes});

  final String label;
  final String value;
  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 2,
          children: [
            Text(label, style: text.bodySmall),
            Text(value, style: text.titleLarge),
            for (final note in notes) Text(note, style: text.bodySmall),
          ],
        ),
      ),
    );
  }
}
