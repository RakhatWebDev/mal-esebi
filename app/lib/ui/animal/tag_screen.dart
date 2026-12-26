import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/inzh.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/above_keyboard.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';
import '../common/saving.dart';
import '../common/toast.dart';
import '../scan/new_number.dart';
import '../scan/scan_button.dart';
import '../scan/scan_screen.dart';
import '../shell/app_page.dart';
import 'date_field.dart';
import 'dates.dart';
import 'inzh_field.dart';
import 'show_field.dart';
import 'tag_field.dart';

/// Gives an official tag to an animal with a temporary number, or a new tag to
/// one that has lost its own. Its weighings and its card stay.
class TagScreen extends ConsumerStatefulWidget {
  const TagScreen(this.animal, {super.key});

  /// As it was when the form was opened.
  final Animal animal;

  @override
  ConsumerState<TagScreen> createState() => _TagScreenState();
}

class _TagScreenState extends ConsumerState<TagScreen> with Saving {
  final _tag = TextEditingController();
  final _inzh = TextEditingController();
  final _tagFocus = FocusNode();
  final _inzhFocus = FocusNode();
  FieldError? _tagError;
  FieldError? _inzhError;

  /// The vet enters an animal into the register when its first tag is put on.
  late final bool _isFirst = widget.animal.tagTemp;
  late CalendarDate? _registered = ref.read(todayProvider);

  late final _numbers = NumberFields(tag: _tag, inzh: _inzh);

  /// Once given, the number stays with the animal whatever its tag is.
  late bool _asksInzh = widget.animal.inzh == null;

  @override
  void dispose() {
    _tag.dispose();
    _inzh.dispose();
    _tagFocus.dispose();
    _inzhFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    // They are read only while something listens to them.
    final animals = [
      ...?ref.watch(herdProvider).value,
      ...?ref.watch(leftHerdProvider).value,
    ];
    return Scaffold(
      body: AppPage(
        title: _isFirst ? l10n.tagPlaced : l10n.tagReplace,
        backLabel: l10n.cancel,
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text(
                  l10n.animalTitle(widget.animal.tag),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TagField(
                  label: l10n.fieldNewTag,
                  controller: _tag,
                  focusNode: _tagFocus,
                  error: _tagError?.call(l10n),
                  onChanged: () => setState(() => _tagError = null),
                  trailing: ScanButton(onPressed: () => _scan(animals)),
                ),
                if (_asksInzh)
                  InzhField(
                    controller: _inzh,
                    focusNode: _inzhFocus,
                    error: _inzhError?.call(l10n),
                    onChanged: () => setState(() => _inzhError = null),
                  ),
                if (_isFirst)
                  DateField(
                    label: l10n.fieldRegisteredDate,
                    date: _registered,
                    today: today,
                    first: firstDayAfter(
                      widget.animal.birthApprox
                          ? null
                          : widget.animal.birthDate,
                      today,
                    ),
                    onChanged: (date) => setState(() => _registered = date),
                    onCleared: () => setState(() => _registered = null),
                  ),
                AboveKeyboard(
                  fields: [_tagFocus, _inzhFocus],
                  child: FilledButton(
                    onPressed: () => save(() => _setTag(animals)),
                    child: Text(l10n.save),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// [animals] are all that can have the same number already.
  Future<void> _scan(List<HerdEntry> animals) async {
    final number = await scanForNumber(context);
    if (number == null || !mounted) return;
    final known = widget.animal.inzh;
    setState(() {
      // With another number the tag is of another animal, or the number on the
      // card is wrong.
      _asksInzh = known == null || inzhParts(number) != null && number != known;
      if (!_asksInzh) {
        _tag.clear();
        _inzh.clear();
      }
      _numbers.fill(number);
      _tagError = null;
      _inzhError =
          inzhError(readInzh(_inzh), id: widget.animal.id, animals: animals) ??
          // Only a warning: the person can save it.
          (known != null && _asksInzh
              ? (l10n) => l10n.errorInzhOther(known)
              : null);
    });
  }

  /// [animals] are all that can have the same number already.
  Future<void> _setTag(List<HerdEntry> animals) async {
    final id = widget.animal.id;
    final tag = _tag.text.trim();
    final inzh = readInzh(_inzh);
    final tagError = tag.isEmpty
        ? (AppLocalizations l10n) => l10n.errorTagEmpty
        : null;
    final wrongInzh = inzhError(inzh, id: id, animals: animals);
    if (tagError != null || wrongInzh != null) {
      setState(() {
        _tagError = tagError;
        _inzhError = wrongInzh;
      });
      return showField(tagError != null ? _tagFocus : _inzhFocus);
    }
    try {
      await ref
          .read(animalRepositoryProvider)
          .setTag(
            id,
            tag,
            inzh: inzh,
            registeredDate: _isFirst ? _registered : null,
          );
    } on TagTakenException {
      if (!mounted) return;
      setState(() => _tagError = (l10n) => l10n.errorTagTaken(tag));
      return showField(_tagFocus);
    }
    if (!mounted) return;
    showToast(context, AppLocalizations.of(context).doneTag(tag));
    Navigator.pop(context);
  }
}
