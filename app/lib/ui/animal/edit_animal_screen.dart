import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';
import '../common/saving.dart';
import '../common/toast.dart';
import '../shell/app_page.dart';
import 'age_form.dart';
import 'date_field.dart';
import 'dates.dart';
import 'inzh_field.dart';
import 'parents.dart';
import 'parents_form.dart';
import 'show_field.dart';
import 'species_sex_fields.dart';
import 'tag_field.dart';

class EditAnimalScreen extends ConsumerStatefulWidget {
  const EditAnimalScreen(this.animal, {super.key});

  /// As it was when the form was opened.
  final Animal animal;

  @override
  ConsumerState<EditAnimalScreen> createState() => _EditAnimalScreenState();
}

class _EditAnimalScreenState extends ConsumerState<EditAnimalScreen>
    with Saving {
  late final _tag = TextEditingController(text: widget.animal.tag);
  late final _inzh = TextEditingController(text: widget.animal.inzh);
  late final _ibsprNo = TextEditingController(text: widget.animal.ibsprNo);
  late final _parents = ParentsForm(from: widget.animal);
  final _tagFocus = FocusNode();
  final _inzhFocus = FocusNode();
  late final _age = AgeForm(
    from: (date: widget.animal.birthDate, approx: widget.animal.birthApprox),
    today: ref.read(todayProvider),
  );
  late Species _species = widget.animal.species;
  late Sex _sex = widget.animal.sex;
  late CalendarDate? _registered = widget.animal.registeredDate;
  late CalendarDate? _bought = widget.animal.purchaseDate;
  FieldError? _tagError;
  FieldError? _inzhError;

  @override
  void dispose() {
    _tag.dispose();
    _inzh.dispose();
    _ibsprNo.dispose();
    _parents.dispose();
    _tagFocus.dispose();
    _inzhFocus.dispose();
    _age.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final bought = _bought != null;
    return Scaffold(
      body: AppPage(
        title: l10n.editTitle,
        backLabel: l10n.cancel,
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                TagField(
                  label: l10n.fieldTag,
                  controller: _tag,
                  focusNode: _tagFocus,
                  // A temporary number has a slash.
                  keyboardType: widget.animal.tagTemp
                      ? TextInputType.datetime
                      : TextInputType.number,
                  error: _tagError?.call(l10n),
                  onChanged: () => setState(() => _tagError = null),
                ),
                SpeciesSexFields(
                  species: _species,
                  sex: _sex,
                  onSpecies: (species) => setState(() => _species = species),
                  onSex: (sex) => setState(() => _sex = sex),
                ),
                AgeFields(form: _age, today: today),
                _date(
                  l10n.fieldPurchaseDate,
                  _bought,
                  (date) => setState(() => _bought = date),
                ),
                MotherField(
                  form: _parents,
                  bought: bought,
                  onChanged: () => setState(() {}),
                ),
                SireField(
                  form: _parents,
                  species: _species,
                  bought: bought,
                  onChanged: () => setState(() {}),
                ),
                if (!widget.animal.tagTemp || widget.animal.inzh != null) ...[
                  InzhField(
                    controller: _inzh,
                    focusNode: _inzhFocus,
                    error: _inzhError?.call(l10n),
                    onChanged: () => setState(() => _inzhError = null),
                  ),
                  _date(
                    l10n.fieldRegisteredDate,
                    _registered,
                    (date) => setState(() => _registered = date),
                  ),
                ],
                if (_asksForIbsprNo)
                  TagField(
                    label: l10n.fieldIbsprNo,
                    controller: _ibsprNo,
                    keyboardType: TextInputType.text,
                  ),
                FilledButton(
                  onPressed: () => save(_edit),
                  child: Text(l10n.save),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// A day after the birth, as it is entered now.
  Widget _date(
    String label,
    CalendarDate? date,
    ValueChanged<CalendarDate?> onChanged,
  ) => ListenableBuilder(
    listenable: _age,
    builder: (_, _) {
      final today = ref.watch(todayProvider);
      return DateField(
        label: label,
        date: date,
        today: today,
        first: firstDayAfter(_age.exactDate, today),
        onChanged: onChanged,
        onCleared: () => onChanged(null),
      );
    },
  );

  /// Only bulls have this number on their own card.
  bool get _asksForIbsprNo =>
      widget.animal.ibsprNo != null ||
      _sex == Sex.male && _species == Species.cattle;

  Future<void> _edit() async {
    final birth = _age.read(ref.read(todayProvider));
    final tag = _tag.text.trim();
    if (tag.isEmpty) return _showTagError((l10n) => l10n.errorTagEmpty);
    if (birth == null) return showField(_age.yearsFocus);
    // An old mistake does not stop another correction.
    final isSameInzh = _inzh.text == (widget.animal.inzh ?? '');
    final inzh = isSameInzh ? widget.animal.inzh : readInzh(_inzh);
    final wrongInzh = isSameInzh
        ? null
        : inzhError(
            inzh,
            id: widget.animal.id,
            animals: [
              ...?ref.read(herdProvider).value,
              ...?ref.read(leftHerdProvider).value,
            ],
          );
    if (wrongInzh != null) {
      setState(() => _inzhError = wrongInzh);
      return showField(_inzhFocus);
    }

    final bought = _bought != null;
    final sire = _parents.readSire(
      ref.read(parentsProvider(Sex.male)),
      _species,
      bought: bought,
    );
    final ibsprNo = _ibsprNo.text.trim();
    try {
      await ref
          .read(animalRepositoryProvider)
          .edit(
            from: widget.animal,
            to: widget.animal.copyWith(
              tag: tag,
              species: _species,
              sex: _sex,
              birthDate: birth.date,
              birthApprox: birth.approx,
              motherTag: _parents.motherTag(
                ref.read(parentsProvider(Sex.female)),
                bought: bought,
              ),
              sireTag: sire.tag,
              sireNo: sire.number,
              purchaseDate: _bought,
              inzh: inzh,
              registeredDate: _registered,
              dueDate: _sex == Sex.male ? null : widget.animal.dueDate,
              ibsprNo: ibsprNo.isEmpty || !_asksForIbsprNo ? null : ibsprNo,
            ),
          );
    } on TagTakenException {
      if (mounted) _showTagError((l10n) => l10n.errorTagTaken(tag));
      return;
    }
    if (!mounted) return;
    showToast(context, AppLocalizations.of(context).doneSaved);
    Navigator.pop(context);
  }

  void _showTagError(FieldError error) {
    setState(() => _tagError = error);
    showField(_tagFocus);
  }
}
