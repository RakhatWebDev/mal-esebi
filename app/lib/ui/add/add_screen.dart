import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/models/models.dart';
import '../../domain/tags.dart';
import '../../l10n/app_localizations.dart';
import '../animal/age_form.dart';
import '../animal/choice.dart';
import '../animal/saving.dart';
import '../animal/show_field.dart';
import '../animal/species_sex_fields.dart';
import '../animal/tag_field.dart';
import '../common/clock.dart';
import '../common/number_field.dart';
import '../common/numbers.dart';
import '../common/toast.dart';
import '../herd/herd_view.dart';
import '../shell/app_page.dart';
import '../shell/router.dart';

class AddScreen extends ConsumerStatefulWidget {
  const AddScreen({super.key, this.many = false});

  /// Opens the form for a whole group.
  final bool many;

  @override
  ConsumerState<AddScreen> createState() => _AddScreenState();
}

/// The fields that can have a mistake. The age has its own error.
enum _Field { tag, weight, firstTag, count }

/// Not ready texts: the language can be changed while the errors are shown.
typedef _Errors = Map<_Field, String Function(AppLocalizations l10n)>;

class _AddScreenState extends ConsumerState<AddScreen> with Saving {
  final _text = {
    for (final field in _Field.values) field: TextEditingController(),
  };
  final _focus = {for (final field in _Field.values) field: FocusNode()};
  _Errors _errors = {};
  final _mother = TextEditingController();
  late AgeForm _age = AgeForm(today: ref.read(todayProvider));
  Species _species = Species.cattle;
  Sex _sex = Sex.female;
  bool _isOpen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The section stays alive while another one is open, only without its
    // animations, so this is how it learns that it was opened.
    final isOpen = TickerMode.valuesOf(context).enabled;
    if (isOpen && !_isOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _startTyping());
    } else if (!isOpen && _isOpen) {
      // Otherwise the keyboard would stay over the next section, and here it
      // would not open again. Not after the frame: by then the next section can
      // have put the cursor into its own field.
      FocusScope.of(context, createDependency: false).unfocus();
    }
    _isOpen = isOpen;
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
    _mother.dispose();
    _age.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
              if (widget.many)
                ..._groupTags(l10n)
              else
                TagField(
                  label: l10n.fieldTag,
                  controller: _text[_Field.tag]!,
                  focusNode: _focus[_Field.tag],
                  error: _errors[_Field.tag]?.call(l10n),
                  onChanged: () => _typed(_Field.tag),
                ),
              SpeciesSexFields(
                species: _species,
                sex: _sex,
                onSpecies: (species) => setState(() => _species = species),
                onSex: (sex) => setState(() => _sex = sex),
              ),
              AgeFields(form: _age, today: ref.watch(todayProvider)),
              if (!widget.many) ...[
                TagField(
                  label: l10n.fieldMother,
                  hint: l10n.fieldMotherHint,
                  controller: _mother,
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
    final birth = _check({
      if (tag.isEmpty) _Field.tag: (l10n) => l10n.errorTagEmpty,
      if (weight.isNotEmpty && !(kg != null && kg > 0 && kg < Weighing.maxKg))
        _Field.weight: (l10n) => l10n.errorKg,
    });
    if (birth == null) return;

    final mother = _mother.text.trim();
    final String id;
    try {
      id = await ref
          .read(animalRepositoryProvider)
          .add(
            _draft(tag, birth, mother: mother.isEmpty ? null : mother),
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
      for (final tag in tagRange(first, count.toInt())) _draft(tag, birth),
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
      if (errors.containsKey(_Field.weight)) _focus[_Field.weight]!,
    ];
    if (wrong.isEmpty) return birth;
    showField(wrong.first);
    return null;
  }

  AnimalDraft _draft(String tag, Birth birth, {String? mother}) => AnimalDraft(
    tag: tag,
    species: _species,
    sex: _sex,
    birthDate: birth.date,
    birthApprox: birth.approx,
    motherTag: mother,
  );

  /// Empties the form for the next animal and shows what was added.
  void _leave(String message, String address) {
    final oldAge = _age;
    setState(() {
      for (final text in _text.values) {
        text.clear();
      }
      _mother.clear();
      _age = AgeForm(today: ref.read(todayProvider));
      _species = Species.cattle;
      _sex = Sex.female;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => oldAge.dispose());
    showToast(context, message);
    final top = _focus[widget.many ? _Field.firstTag : _Field.tag]!.context;
    if (top != null) Scrollable.of(top).position.jumpTo(0);
    Router.neglect(context, () => context.go(address));
  }
}
