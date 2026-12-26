import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/inzh.dart';
import '../../domain/models/models.dart';
import '../../domain/tagging.dart';
import '../../domain/tags.dart';
import '../../l10n/app_localizations.dart';
import '../animal/age_form.dart';
import '../animal/choice.dart';
import '../animal/date_field.dart';
import '../animal/dates.dart';
import '../animal/inzh_field.dart';
import '../animal/parents.dart';
import '../animal/parents_form.dart';
import '../animal/saving.dart';
import '../animal/show_field.dart';
import '../animal/species_sex_fields.dart';
import '../animal/tag_field.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';
import '../common/number_field.dart';
import '../common/numbers.dart';
import '../common/toast.dart';
import '../herd/herd_view.dart';
import '../import/herd_list_screen.dart';
import '../scan/new_number.dart';
import '../scan/scan_button.dart';
import '../scan/scan_screen.dart';
import '../shell/app_page.dart';
import '../shell/router.dart';
import 'new_calf.dart';

class AddScreen extends ConsumerStatefulWidget {
  const AddScreen({super.key, this.many = false});

  /// Opens the form for a whole group.
  final bool many;

  @override
  ConsumerState<AddScreen> createState() => _AddScreenState();
}

/// The fields that can have a mistake. The age has its own error.
enum _Field { tag, inzh, weight, firstTag, count }

typedef _Errors = Map<_Field, FieldError>;

class _AddScreenState extends ConsumerState<AddScreen> with Saving {
  final _text = {
    for (final field in _Field.values) field: TextEditingController(),
  };
  final _focus = {for (final field in _Field.values) field: FocusNode()};
  late final _numbers = NumberFields(
    tag: _text[_Field.tag]!,
    inzh: _text[_Field.inzh]!,
  );
  _Errors _errors = {};
  final _parents = ParentsForm();
  late AgeForm _age = AgeForm(today: ref.read(todayProvider));
  Species _species = Species.cattle;

  /// The one that a person has chosen: [_species] also follows the mother.
  Species _chosenSpecies = Species.cattle;
  Sex _sex = Sex.female;
  CalendarDate? _bought;
  bool _isOpen = false;

  /// The animal has no official tag yet, so its number is temporary.
  bool _noTag = false;

  /// The temporary number as the app has made it up. Another one in the field
  /// was typed by a person and stays.
  String _suggestedTag = '';

  /// The date of birth that the app has put in itself.
  CalendarDate? _assumedBirth;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The section stays alive while another one is open, only without its
    // animations, so this is how it learns that it was opened.
    final isOpen = TickerMode.valuesOf(context).enabled;
    if (isOpen && !_isOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final number = ref.read(newNumberProvider.notifier).take();
        final mother = ref.read(newCalfProvider.notifier).take();
        if (number == null && mother == null) return _startTyping();
        // It is not the animal that was being added before.
        _clear();
        if (number != null) _fillNumber(number);
        if (mother != null) _fillMother(mother);
      });
    } else if (!isOpen && _isOpen) {
      // Otherwise the keyboard would stay over the next section, and here it
      // would not open again. Not after the frame: by then the next section can
      // have put the cursor into its own field.
      FocusScope.of(context, createDependency: false).unfocus();
    }
    _isOpen = isOpen;
  }

  @override
  void didUpdateWidget(AddScreen old) {
    super.didUpdateWidget(old);
    // The switch is not on the form for a group.
    if (_noTag && widget.many != old.many) {
      widget.many ? _forgetAssumedBirth() : _assumeBirth();
    }
  }

  /// Puts the cursor into the first field, unless the form is already begun.
  void _startTyping() {
    if (!mounted || !_isOpen || !appOpensKeyboard) return;
    final first = widget.many ? _Field.firstTag : _Field.tag;
    if (_text[first]!.text.isEmpty) _focus[first]!.requestFocus();
  }

  @override
  void dispose() {
    for (final text in _text.values) {
      text.dispose();
    }
    for (final focus in _focus.values) {
      focus.dispose();
    }
    _parents.dispose();
    _age.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final number = await scanForNumber(context);
    if (number != null && mounted) _fillNumber(number);
  }

  void _fillNumber(String number) {
    if (_noTag) {
      // The scanned tag is on the animal already, instead of this number.
      _text[_Field.tag]!.clear();
      _suggestedTag = '';
      _setNoTag(false);
    }
    _numbers.fill(number);
    if (inzhParts(number)?.species case final species?) {
      _chosenSpecies = species;
    }
    _followMother();
    final wrongInzh = _inzhError(readInzh(_text[_Field.inzh]!));
    setState(() {
      _errors.remove(_Field.tag);
      wrongInzh == null
          ? _errors.remove(_Field.inzh)
          : _errors[_Field.inzh] = wrongInzh;
    });
    if (wrongInzh != null) showField(_focus[_Field.inzh]!);
  }

  /// For her calf, born today and without a tag.
  void _fillMother(Animal mother) {
    _parents.mother.text = mother.tag;
    _chosenSpecies = mother.species;
    _setNoTag(true);
    _followMother();
  }

  FieldError? _inzhError(String? inzh) => inzhError(
    inzh,
    animals: [
      ...?ref.read(herdProvider).value,
      ...?ref.read(leftHerdProvider).value,
    ],
  );

  void _setNoTag(bool noTag) {
    setState(() {
      _noTag = noTag;
      if (!noTag) return;
      // It was the tag of another animal, of the mother for example.
      _numbers.clear();
      _errors.remove(_Field.inzh);
    });
    noTag ? _assumeBirth() : _forgetAssumedBirth();
    _suggestTag();
    if (noTag && _parents.mother.text.isEmpty) showField(_parents.motherFocus);
  }

  /// Almost always it is a calf that was born today.
  void _assumeBirth() {
    if (_age.byHand || _age.date != null || _bought != null) return;
    _age.date = _assumedBirth = ref.read(todayProvider);
  }

  void _forgetAssumedBirth() {
    if (_age.date != null && _age.date == _assumedBirth) _age.date = null;
    _assumedBirth = null;
  }

  void _setBought(CalendarDate? date) {
    setState(() => _bought = date);
    if (date != null) _forgetAssumedBirth();
    _followMother();
  }

  void _followMother() {
    setState(() => _species = _mother?.species ?? _chosenSpecies);
    _suggestTag();
  }

  /// The mother in the herd whose number is typed.
  HerdEntry? get _mother => _bought == null
      ? _parents.motherIn(ref.read(parentsProvider(Sex.female)))
      : null;

  /// Puts the next free number after the number of the mother into the field.
  void _suggestTag() {
    final tag = _text[_Field.tag]!;
    if (tag.text != _suggestedTag) return;
    _suggestedTag = _noTag
        ? temporaryTag(
                _mother?.tag ?? _parents.mother.text,
                ref.read(herdProvider).value ?? const [],
              ) ??
              ''
        : '';
    if (tag.text == _suggestedTag) return;
    tag.text = _suggestedTag;
    _typed(_Field.tag);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Another phone can take the number while the form is being filled in.
    ref.listen(herdProvider, (_, _) => _suggestTag());
    return AppPage(
      title: l10n.addTitle,
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Choice(
                options: {false: l10n.addOne, true: l10n.addMany},
                chosen: widget.many,
                // In the address, so that «Добавить группой» on another screen
                // always opens the group.
                onChosen: (many) => Router.neglect(
                  context,
                  () => context.go(many ? Routes.addMany : Routes.add),
                ),
              ),
              OutlinedButton(
                onPressed: () => openHerdList(context),
                child: Text(l10n.importTitle),
              ),
              if (widget.many) ..._groupTags(l10n) else ..._tag(l10n),
              // A calf without a tag is called by the number of its mother.
              if (!widget.many && _noTag) ..._parentFields(),
              SpeciesSexFields(
                species: _species,
                sex: _sex,
                onSpecies: (species) =>
                    setState(() => _species = _chosenSpecies = species),
                onSex: (sex) => setState(() => _sex = sex),
              ),
              AgeFields(form: _age, today: ref.watch(todayProvider)),
              _purchaseDate(l10n),
              if (!widget.many && !_noTag) ..._parentFields(),
              if (!widget.many) ...[
                if (!_noTag)
                  InzhField(
                    controller: _text[_Field.inzh]!,
                    focusNode: _focus[_Field.inzh]!,
                    error: _errors[_Field.inzh]?.call(l10n),
                    onChanged: () => _typed(_Field.inzh),
                  ),
                _number(l10n, _Field.weight, decimals: 1),
              ],
              FilledButton(
                onPressed: () => save(widget.many ? _addGroup : _addOne),
                child: Text(widget.many ? l10n.addManySubmit : l10n.save),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _tag(AppLocalizations l10n) => [
    TagField(
      label: l10n.fieldTag,
      controller: _text[_Field.tag]!,
      focusNode: _focus[_Field.tag],
      // A temporary number has a slash, which is not among the digits.
      keyboardType: _noTag ? TextInputType.datetime : TextInputType.number,
      error: _errors[_Field.tag]?.call(l10n),
      onChanged: () => _typed(_Field.tag),
      trailing: ScanButton(onPressed: _scan),
    ),
    // Its splashes are painted on this. When a screen opens over this one, the
    // animation has a background of its own that would hide them.
    Material(
      type: MaterialType.transparency,
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(l10n.fieldTagTemp),
        subtitle: _noTag ? Text(l10n.fieldTagTempHint) : null,
        value: _noTag,
        onChanged: _setNoTag,
      ),
    ),
  ];

  /// They move up when the animal has no tag. With keys they stay the same
  /// fields, so the cursor and the keyboard are not lost.
  List<Widget> _parentFields() => [
    MotherField(
      key: const ValueKey(Sex.female),
      form: _parents,
      bought: _bought != null,
      onChanged: _followMother,
    ),
    SireField(
      key: const ValueKey(Sex.male),
      form: _parents,
      species: _species,
      bought: _bought != null,
      onChanged: () => setState(() {}),
    ),
  ];

  Widget _purchaseDate(AppLocalizations l10n) => ListenableBuilder(
    listenable: _age,
    builder: (_, _) {
      final today = ref.watch(todayProvider);
      return DateField(
        label: l10n.fieldPurchaseDate,
        date: _bought,
        today: today,
        // Nobody is bought before the birth that a person has entered.
        first: firstDayAfter(
          _age.exactDate == _assumedBirth ? null : _age.exactDate,
          today,
        ),
        onChanged: _setBought,
        onCleared: () => _setBought(null),
      );
    },
  );

  List<Widget> _groupTags(AppLocalizations l10n) => [
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Expanded(child: _number(l10n, _Field.firstTag)),
        Expanded(child: _number(l10n, _Field.count)),
      ],
    ),
    Text(l10n.addManyHint, style: Theme.of(context).textTheme.bodySmall),
  ];

  Widget _number(AppLocalizations l10n, _Field field, {int decimals = 0}) =>
      NumberField(
        label: switch (field) {
          _Field.tag => l10n.fieldTag,
          _Field.inzh => l10n.fieldInzh,
          _Field.weight => l10n.fieldFirstWeight,
          _Field.firstTag => l10n.fieldFromTag,
          _Field.count => l10n.fieldCount,
        },
        controller: _text[field]!,
        focusNode: _focus[field],
        decimals: decimals,
        error: _errors[field]?.call(l10n),
        onChanged: (_) => _typed(field),
      );

  void _typed(_Field field) {
    if (_errors.containsKey(field)) setState(() => _errors.remove(field));
  }

  Future<void> _addOne() async {
    final tag = _text[_Field.tag]!.text.trim();
    final weight = _text[_Field.weight]!.text;
    final kg = parseNumber(weight);
    final inzh = _noTag ? null : readInzh(_text[_Field.inzh]!);
    final birth = _check({
      if (tag.isEmpty) _Field.tag: (l10n) => l10n.errorTagEmpty,
      _Field.inzh: ?_inzhError(inzh),
      if (weight.isNotEmpty && !(kg != null && kg > 0 && kg < Weighing.maxKg))
        _Field.weight: (l10n) => l10n.errorKg,
    });
    if (birth == null) return;

    final bought = _bought != null;
    final sire = _parents.readSire(
      ref.read(parentsProvider(Sex.male)),
      _species,
      bought: bought,
    );
    final String id;
    try {
      id = await ref
          .read(animalRepositoryProvider)
          .add(
            AnimalDraft(
              tag: tag,
              tagTemp: _noTag,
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
              inzh: inzh,
              purchaseDate: _bought,
            ),
            firstWeighing: kg == null
                ? null
                : WeighingDraft(date: ref.read(todayProvider), kg: kg),
          );
    } on TagTakenException {
      if (mounted) _check({_Field.tag: (l10n) => l10n.errorTagTaken(tag)});
      return;
    }
    if (!mounted) return;
    _leave(AppLocalizations.of(context).doneAdded(tag), Routes.animal(id));
  }

  Future<void> _addGroup() async {
    final first = _text[_Field.firstTag]!.text;
    final count = parseNumber(_text[_Field.count]!.text) ?? 0;
    final birth = _check({
      if (first.isEmpty) _Field.firstTag: (l10n) => l10n.errorTagEmpty,
      if (count < 1 || count > AnimalRepository.maxBatch)
        _Field.count: (l10n) => l10n.errorCount,
    });
    if (birth == null) return;

    final result = await ref.read(animalRepositoryProvider).addBatch([
      for (final tag in tagRange(first, count.toInt()))
        AnimalDraft(
          tag: tag,
          species: _species,
          sex: _sex,
          birthDate: birth.date,
          birthApprox: birth.approx,
          purchaseDate: _bought,
        ),
    ]);
    if (!mounted) return;
    ref.read(herdViewProvider.notifier).show();
    _leave(
      AppLocalizations.of(context).doneAddedMany(result.added, result.skipped),
      Routes.herd,
    );
  }

  /// Shows [errors] and the error of the age. Null when there is any.
  Birth? _check(_Errors errors) {
    setState(() => _errors = errors);
    final birth = _age.read(ref.read(todayProvider));
    final wrong = [
      // In the order in which they stand on the screen.
      for (final field in [_Field.tag, _Field.firstTag, _Field.count])
        if (errors.containsKey(field)) _focus[field]!,
      if (birth == null) _age.yearsFocus,
      for (final field in [_Field.inzh, _Field.weight])
        if (errors.containsKey(field)) _focus[field]!,
    ];
    if (wrong.isEmpty) return birth;
    showField(wrong.first);
    return null;
  }

  /// Empties the form for the next animal and shows what was added.
  void _leave(String message, String address) {
    _clear();
    showToast(context, message);
    Router.neglect(context, () => context.go(address));
  }

  void _clear() {
    final oldAge = _age;
    setState(() {
      _numbers.clear();
      for (final text in _text.values) {
        text.clear();
      }
      _errors = {};
      _parents.clear();
      _bought = null;
      _noTag = false;
      _suggestedTag = '';
      _assumedBirth = null;
      _age = AgeForm(today: ref.read(todayProvider));
      _species = _chosenSpecies = Species.cattle;
      _sex = Sex.female;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => oldAge.dispose());
    final top = _focus[widget.many ? _Field.firstTag : _Field.tag]!.context;
    if (top != null) Scrollable.of(top).position.jumpTo(0);
  }
}
