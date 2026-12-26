import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/clock.dart';
import '../common/toast.dart';
import '../shell/app_page.dart';
import 'age_form.dart';
import 'saving.dart';
import 'show_field.dart';
import 'species_sex_fields.dart';
import 'tag_field.dart';

/// Not a ready text: the language can be changed while the error is shown.
typedef _TagError = String Function(AppLocalizations l10n);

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
  late final _mother = TextEditingController(text: widget.animal.motherTag);
  final _tagFocus = FocusNode();
  late final _age = AgeForm(
    from: (date: widget.animal.birthDate, approx: widget.animal.birthApprox),
    today: ref.read(todayProvider),
  );
  late Species _species = widget.animal.species;
  late Sex _sex = widget.animal.sex;
  _TagError? _tagError;

  @override
  void dispose() {
    _tag.dispose();
    _mother.dispose();
    _tagFocus.dispose();
    _age.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
                  error: _tagError?.call(l10n),
                  onChanged: () => setState(() => _tagError = null),
                ),
                SpeciesSexFields(
                  species: _species,
                  sex: _sex,
                  onSpecies: (species) => setState(() => _species = species),
                  onSex: (sex) => setState(() => _sex = sex),
                ),
                AgeFields(form: _age, today: ref.watch(todayProvider)),
                TagField(
                  label: l10n.fieldMother,
                  hint: l10n.fieldMotherHint,
                  controller: _mother,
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

  Future<void> _edit() async {
    final birth = _age.read(ref.read(todayProvider));
    final tag = _tag.text.trim();
    if (tag.isEmpty) return _showTagError((l10n) => l10n.errorTagEmpty);
    if (birth == null) return showField(_age.yearsFocus);

    final mother = _mother.text.trim();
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
              motherTag: mother.isEmpty ? null : mother,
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

  void _showTagError(_TagError error) {
    setState(() => _tagError = error);
    showField(_tagFocus);
  }
}
