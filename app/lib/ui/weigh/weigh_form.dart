import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../data/services/lidar_weigh_service.dart';
import '../../domain/age.dart';
import '../../domain/groups.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../animal/dates.dart';
import '../animal/saving.dart';
import '../animal/show_field.dart';
import '../common/animal_row.dart';
import '../common/animal_texts.dart';
import '../common/app_card.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';
import '../common/labeled_field.dart';
import '../common/number_field.dart';
import '../common/numbers.dart';
import '../common/theme.dart';
import '../common/toast.dart';
import '../scan/scan_button.dart';
import '../scan/scan_screen.dart';
import '../shell/router.dart';

final _lidarSupportedProvider = FutureProvider<bool>(
  (ref) => ref.watch(lidarWeighServiceProvider).isSupported(),
);

/// Weighs one animal after another: tag, kilograms, the next tag. The keyboard
/// stays open all the time.
class WeighForm extends ConsumerStatefulWidget {
  const WeighForm({super.key});

  @override
  ConsumerState<WeighForm> createState() => _WeighFormState();
}

class _WeighFormState extends ConsumerState<WeighForm>
    with WidgetsBindingObserver, Saving {
  final _tag = TextEditingController();
  final _kg = TextEditingController();
  final _tagFocus = FocusNode();
  final _kgFocus = FocusNode();
  final _saveButton = GlobalKey();

  /// Null is today, also after midnight.
  CalendarDate? _date;

  /// A mistake is shown after a try to save, until the field is changed.
  bool _checkTag = false;
  bool _checkKg = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _kgFocus.addListener(_showSaveButton);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tag.dispose();
    _kg.dispose();
    _tagFocus.dispose();
    _kgFocus.dispose();
    super.dispose();
  }

  /// Called while the keyboard opens.
  @override
  void didChangeMetrics() => _showSaveButton();

  /// Scrolls the button above the keyboard while the weight is typed: the
  /// number keyboard of an iPhone has no key that would save.
  void _showSaveButton() {
    if (!_kgFocus.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final button = _saveButton.currentContext?.findRenderObject();
      if (button == null || !_kgFocus.hasFocus) return;
      // With some room, so that a thumb does not hit the keyboard instead.
      button.showOnScreen(rect: button.paintBounds.inflate(12));
    });
  }

  String get _typedTag => _tag.text.trim();

  /// The weight in the field, null when it is not a possible one.
  double? get _typedKg => switch (parseNumber(_kg.text)) {
    final kg? when kg > 0 && kg < Weighing.maxKg => kg,
    _ => null,
  };

  /// More than one when two phones used the same tag.
  List<HerdEntry> _found(List<HerdEntry> herd) => [
    for (final animal in herd)
      if (animal.tag == _typedTag) animal,
  ];

  String? _tagError(
    AppLocalizations l10n,
    List<HerdEntry> herd,
    List<HerdEntry> found,
  ) {
    final tag = _typedTag;
    if (tag.isEmpty) return _checkTag ? l10n.errorTagEmpty : null;
    if (found.length > 1) return l10n.todayTagConflict(tag);
    if (found.isNotEmpty) return null;
    final isUnfinished = herd.any((animal) => animal.tag.startsWith(tag));
    return _checkTag || !isUnfinished ? l10n.errorTagUnknown(tag) : null;
  }

  /// The one animal to weigh. Null when the tag has to be corrected first.
  HerdEntry? _animal() =>
      _found(ref.read(herdProvider).requireValue).singleOrNull;

  Future<void> _scan() async {
    final animal = await scanForAnimal(context);
    if (animal == null || !mounted) return;
    setState(() {
      _tag.text = animal.tag;
      _checkTag = false;
    });
    // The message about the last one lies over the button.
    hideToast(context);
    _moveTo(_kgFocus);
  }

  void _askForTag() {
    setState(() => _checkTag = true);
    _moveTo(_tagFocus);
    showField(_tagFocus);
  }

  void _askForKg() {
    setState(() => _checkKg = true);
    _moveTo(_kgFocus);
    showField(_kgFocus);
  }

  /// Safari does not open the keyboard for the app, but keeps an open one when
  /// the cursor goes on to another field.
  void _moveTo(FocusNode field) {
    if (appOpensKeyboard || _tagFocus.hasFocus || _kgFocus.hasFocus) {
      field.requestFocus();
    }
  }

  void _startNext() {
    setState(() {
      _tag.clear();
      _kg.clear();
      _checkTag = _checkKg = false;
    });
    _moveTo(_tagFocus);
  }

  Future<void> _weighOnScales() async {
    final animal = _animal();
    if (animal == null) return _askForTag();
    final kg = _typedKg;
    if (kg == null) return _askForKg();
    final kgText = _kg.text;
    // Before the weighing is saved: the next tag may be typed at once.
    _startNext();
    try {
      await _add(
        animal,
        WeighingDraft(date: _date ?? ref.read(todayProvider), kg: kg),
      );
    } catch (_) {
      if (mounted && _tag.text.isEmpty && _kg.text.isEmpty) {
        setState(() {
          _tag.text = animal.tag;
          _kg.text = kgText;
        });
      }
      rethrow;
    }
  }

  Future<void> _add(HerdEntry animal, WeighingDraft draft) async {
    final l10n = AppLocalizations.of(context);
    await ref.read(weighingRepositoryProvider).add(animal.id, draft);
    if (!mounted) return;
    showToast(context, switch (draft.source) {
      // A weight from a photo is shown only with its range, in the list.
      WeighingSource.photo => l10n.doneSaved,
      _ => l10n.doneWeighed(animal.tag, formatNumber(draft.kg, decimals: 1)),
    });
  }

  Future<void> _weighByPhoto() async {
    final animal = _animal();
    if (animal == null) return _askForTag();
    final l10n = AppLocalizations.of(context);
    final today = ref.read(todayProvider);
    final result = await ref
        .read(lidarWeighServiceProvider)
        .weigh(
          LidarRequest(
            sex: animal.sex,
            ageMonths: switch (animal.birthDate) {
              final birth? => ageMonths(birth, today),
              null => null,
            },
          ),
        );
    if (!mounted) return;
    switch (result) {
      case LidarCancelled():
        break;
      case LidarRefusal(:final reason):
        showToast(context, l10n.cameraRefused(reason.name));
      case LidarWeight():
        await _add(
          animal,
          WeighingDraft(
            date: today,
            kg: result.kg,
            kgLow: result.kgLow,
            kgHigh: result.kgHigh,
            source: WeighingSource.photo,
            measurements: result.measurements,
            modelVersion: result.modelVersion,
          ),
        );
        if (mounted) _startNext();
    }
  }

  Future<void> _chooseDate() async {
    // The keyboard would cover the calendar and come back after it.
    FocusScope.of(context).unfocus();
    final today = ref.read(todayProvider);
    final chosen = await showDatePicker(
      context: context,
      initialDate: _toDateTime(_date ?? today),
      firstDate: DateTime(today.year - maxAgeYears),
      lastDate: _toDateTime(today),
    );
    if (chosen == null || !mounted) return;
    final date = CalendarDate(chosen.year, chosen.month, chosen.day);
    setState(() => _date = date == today ? null : date);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final herd = ref.watch(herdProvider).requireValue;
    final found = _found(herd);
    final byPhoto = ref.watch(_lidarSupportedProvider).value;
    // The model for photos knows only cattle.
    final isSheep = found.any((animal) => animal.species == Species.sheep);
    // All of it is a part of the fields: in a browser a tap outside of them
    // closes the keyboard.
    return TextFieldTapRegion(
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            LabeledField(
              label: l10n.fieldTag,
              trailing: ScanButton(onPressed: _scan),
              child: TextField(
                controller: _tag,
                focusNode: _tagFocus,
                cursorOpacityAnimates: false,
                // Tags are numbers; letters can still be pasted.
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  errorText: _tagError(l10n, herd, found),
                ),
                onChanged: (_) {
                  setState(() => _checkTag = false);
                  // The message about the last one lies over the button.
                  hideToast(context);
                },
                onSubmitted: (_) => _kgFocus.requestFocus(),
              ),
            ),
            for (final animal in found) _FoundAnimal(animal),
            if (found.length > 1)
              Text(l10n.todayTagConflictHint, style: text.bodySmall),
            NumberField(
              label: l10n.fieldKg,
              controller: _kg,
              focusNode: _kgFocus,
              // Not «done», which closes the keyboard.
              textInputAction: TextInputAction.next,
              error: _checkKg ? l10n.errorKg : null,
              onChanged: (_) => setState(() => _checkKg = false),
              onSubmitted: () => save(_weighOnScales),
            ),
            _DateLine(
              date: _date ?? ref.watch(todayProvider),
              isToday: _date == null,
              onPressed: _chooseDate,
            ),
            FilledButton(
              key: _saveButton,
              onPressed: () => save(_weighOnScales),
              child: Text(l10n.weighSave, textAlign: TextAlign.center),
            ),
            if (byPhoto == true && !isSheep)
              OutlinedButton.icon(
                onPressed: () => save(_weighByPhoto),
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(l10n.weighByPhoto),
              )
            else if (byPhoto == false)
              Text(l10n.weighPhotoHint, style: text.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _FoundAnimal extends ConsumerWidget {
  const _FoundAnimal(this.animal);

  final HerdEntry animal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final settings = ref.watch(farmProvider).requireValue.settings;
    return AnimalRow(
      id: animal.id,
      species: animal.species,
      tag: animal.tag,
      group: l10n.groupSingle(groupOf(animal, today, settings).code),
      details: animalDetails(l10n, animal, today: today),
      isExample: animal.isExample,
      onTap: () => context.go(Routes.animal(animal.id)),
    );
  }
}

/// The date of the weighing. It is today most of the time, so it takes less
/// room than a field. Another day stays for the next animals and is marked, so
/// that it is not forgotten there.
class _DateLine extends StatelessWidget {
  const _DateLine({
    required this.date,
    required this.isToday,
    required this.onPressed,
  });

  final CalendarDate date;
  final bool isToday;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          AppLocalizations.of(context).fieldDate,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        TextButton.icon(
          onPressed: onPressed,
          style: isToday
              ? null
              : TextButton.styleFrom(
                  foregroundColor: AppColors.warn,
                  backgroundColor: AppColors.warnSoft,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
          icon: const Icon(Icons.calendar_today_outlined, size: 20),
          label: Text(formatDate(date)),
        ),
      ],
    ),
  );
}

DateTime _toDateTime(CalendarDate date) =>
    DateTime(date.year, date.month, date.day);
