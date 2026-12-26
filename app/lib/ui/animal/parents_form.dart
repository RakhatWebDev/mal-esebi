import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repositories/animal_repository.dart';
import '../../domain/find.dart';
import '../../domain/groups.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/animal_texts.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';
import 'dates.dart';
import 'parents.dart';
import 'tag_field.dart';

/// What is entered in [MotherField] and [SireField].
class ParentsForm {
  /// With [from], starts with the parents that an animal already has.
  ParentsForm({this.from});

  final Animal? from;
  late final mother = TextEditingController(text: from?.motherTag);
  late final sire = TextEditingController(text: from?.sireTag);
  late final sireNo = TextEditingController(text: from?.sireNo);
  final motherFocus = FocusNode();

  /// The number that came together with the name of the father, not from a
  /// person.
  late String? _filledSireNo = from?.sireNo;

  void _chooseSire(Sire chosen) {
    sire.text = chosen.name;
    sireNo.text = _filledSireNo = chosen.number ?? '';
  }

  void _typedSire() {
    // It belongs to the other bull.
    if (sireNo.text == _filledSireNo) sireNo.clear();
    _filledSireNo = null;
  }

  /// The mother that is typed, when it is certain which one it is.
  HerdEntry? motherIn(Parents mothers) =>
      mothers.find(mother.text).singleOrNull;

  /// The tag of the mother, or what is typed when she is not in the herd. The
  /// mother of a [bought] animal is on another farm.
  String? motherTag(Parents mothers, {required bool bought}) =>
      _tag(mother, from?.motherTag, bought ? null : motherIn(mothers));

  ({String? tag, String? number}) readSire(
    Parents sires,
    Species species, {
    required bool bought,
  }) {
    final tag = _tag(
      sire,
      from?.sireTag,
      bought ? null : _sires(sires, sire.text, species).singleOrNull,
    );
    final number = _text(sireNo);
    // A number that is not shown is not lost when something else is corrected.
    final isSame = tag == from?.sireTag && number == from?.sireNo;
    return (
      tag: tag,
      number: isSame || _canHaveNumber(sires, species, bought: bought)
          ? number
          : null,
    );
  }

  /// False when the father is in the herd: his number is on his own card.
  bool _canHaveNumber(Parents sires, Species species, {required bool bought}) =>
      species == Species.cattle &&
      (bought || _sires(sires, sire.text, species).isEmpty);

  void clear() {
    mother.clear();
    sire.clear();
    sireNo.clear();
    _filledSireNo = null;
  }

  void dispose() {
    mother.dispose();
    sire.dispose();
    sireNo.dispose();
    motherFocus.dispose();
  }

  /// What was on the card stays there until a person changes it.
  static String? _tag(
    TextEditingController field,
    String? before,
    HerdEntry? found,
  ) {
    final text = _text(field);
    return text == null || text == before ? text : found?.tag ?? text;
  }

  static String? _text(TextEditingController field) {
    final text = field.text.trim();
    return text.isEmpty ? null : text;
  }
}

List<HerdEntry> _sires(Parents sires, String number, Species species) => [
  for (final sire in sires.find(number))
    if (sire.species == species) sire,
];

/// The number of the mother. Tells whose number it is, so that a mistake is
/// seen at once.
class MotherField extends ConsumerWidget {
  const MotherField({
    super.key,
    required this.form,
    required this.bought,
    required this.onChanged,
  });

  final ParentsForm form;

  /// The mother is on another farm.
  final bool bought;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final number = form.mother.text;
    final mothers = ref.watch(parentsProvider(Sex.female)).find(number);
    // A bull is shown as well: then the mistake is seen.
    final males = ref.watch(parentsProvider(Sex.male)).find(number);
    return ListenableBuilder(
      listenable: form.motherFocus,
      builder: (_, _) => TagField(
        label: l10n.fieldMother,
        hint: l10n.fieldMotherHint,
        controller: form.mother,
        focusNode: form.motherFocus,
        // On another farm she is written down with letters.
        keyboardType: bought ? TextInputType.text : TextInputType.number,
        onChanged: onChanged,
        helper: bought
            ? null
            : parentHint(
                l10n,
                ref,
                number,
                mothers.isNotEmpty ? mothers : males,
                isTyping: form.motherFocus.hasFocus,
              ),
      ),
    );
  }
}

/// The father: a tag or a name. The bulls of the last calves are on buttons,
/// but none is chosen beforehand: a wrong father is worse than none.
class SireField extends ConsumerWidget {
  const SireField({
    super.key,
    required this.form,
    required this.species,
    required this.bought,
    required this.onChanged,
  });

  final ParentsForm form;

  /// Of the calf.
  final Species species;

  /// The father is on another farm.
  final bool bought;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final sires = ref.watch(parentsProvider(Sex.male));
    final herd = ref.watch(herdProvider).value ?? const [];
    final recent = bought ? const <Sire>[] : recentSires(herd, species);
    final found = _sires(sires, form.sire.text, species);
    // His name can be the tag of another animal here.
    final others = [
      ...sires.find(form.sire.text),
      ...ref.watch(parentsProvider(Sex.female)).find(form.sire.text),
    ];
    final typed = form.sire.text.trim();
    // Not while the tag of a bull in the herd is being typed.
    final isAbsent =
        typed.isNotEmpty &&
        (bought ||
            !_isBegun([
              for (final animal in herd)
                if (animal.sex == Sex.male && animal.species == species) animal,
            ], typed));
    final asksForNumber =
        form._canHaveNumber(sires, species, bought: bought) &&
        (isAbsent || form.sireNo.text.isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        TagField(
          label: l10n.fieldSire(species.code),
          hint: l10n.fieldSireHint,
          controller: form.sire,
          keyboardType: TextInputType.text,
          onChanged: () {
            form._typedSire();
            onChanged();
          },
          helper: bought || (found.isEmpty && others.isEmpty)
              ? null
              : parentHint(l10n, ref, typed, found.isNotEmpty ? found : others),
        ),
        if (recent.isNotEmpty)
          Wrap(
            spacing: 8,
            children: [
              for (final sire in recent)
                _SireButton(
                  sire.name,
                  isChosen: sire.name == typed,
                  onPressed: () {
                    form._chooseSire(sire);
                    onChanged();
                  },
                ),
            ],
          ),
        if (asksForNumber)
          TagField(
            label: l10n.fieldSireNo,
            controller: form.sireNo,
            keyboardType: TextInputType.text,
            onChanged: onChanged,
          ),
      ],
    );
  }
}

class _SireButton extends StatelessWidget {
  const _SireButton(
    this.name, {
    required this.isChosen,
    required this.onPressed,
  });

  final String name;
  final bool isChosen;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      selected: isChosen,
      child: isChosen
          ? FilledButton(onPressed: onPressed, child: Text(name))
          : OutlinedButton(onPressed: onPressed, child: Text(name)),
    ),
  );
}

/// Who the animals [found] by the typed [number] are, or that there are none.
///
/// While [isTyping], says nothing about a number that is not finished.
String? parentHint(
  AppLocalizations l10n,
  WidgetRef ref,
  String number,
  List<HerdEntry> found, {
  bool isTyping = false,
}) {
  final typed = number.trim();
  if (typed.isEmpty) return null;
  if (found.isEmpty) {
    final herd = ref.watch(herdProvider).value ?? const [];
    return isTyping && _isBegun(herd, typed)
        ? null
        : l10n.errorTagUnknown(typed);
  }
  // Those who only had the same number earlier are not a mistake in the herd.
  final isConflict =
      found.length > 1 &&
      found.every((one) => one.leftDate == null && one.tag == found.first.tag);
  if (isConflict) return l10n.todayTagConflict(found.first.tag);
  final today = ref.watch(todayProvider);
  final settings = ref.watch(farmProvider).value?.settings;
  return [
    for (final animal in found)
      [
        l10n.animalTitle(animal.tag),
        if (settings != null)
          l10n.groupSingle(groupOf(animal, today, settings).code),
        if ((animal.leftReason, animal.leftDate) case (
          final reason?,
          final date?,
        ))
          l10n.leftOn(reason.code, formatDate(date))
        else if (found.length == 1)
          animalDetails(l10n, animal, today: today),
      ].join(' · '),
  ].join('\n');
}

/// Whether [typed] can be the beginning of a tag of one of [animals].
bool _isBegun(Iterable<HerdEntry> animals, String typed) =>
    animals.any((animal) => animal.tag.startsWith(typed));
