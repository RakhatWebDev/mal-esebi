import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/find.dart';
import '../../domain/groups.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../animal/dates.dart';
import '../animal/leave_form.dart';
import '../animal/leave_row.dart';
import '../animal/parents_form.dart';
import '../animal/saving.dart';
import '../animal/show_field.dart';
import '../animal/tag_field.dart';
import '../common/animal_row.dart';
import '../common/animal_texts.dart';
import '../common/app_card.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';
import '../common/toast.dart';
import '../scan/scan_button.dart';
import '../scan/scan_screen.dart';
import '../shell/app_page.dart';
import '../shell/router.dart';

/// Marks one animal after another that left the herd: the reason and the day
/// stay, only the numbers are typed. The keyboard stays open all the time.
class MarkLeftScreen extends ConsumerStatefulWidget {
  const MarkLeftScreen({super.key});

  @override
  ConsumerState<MarkLeftScreen> createState() => _MarkLeftScreenState();
}

class _MarkLeftScreenState extends ConsumerState<MarkLeftScreen>
    with WidgetsBindingObserver, Saving {
  final _form = LeaveForm();
  final _number = TextEditingController();
  final _numberFocus = FocusNode();
  final _saveButton = GlobalKey();
  late final _focuses = [_numberFocus, _form.kgFocus, _form.priceFocus];

  /// What the numbers are typed for now, to notice when it is changed.
  (LeftReason?, CalendarDate?) _markedAs = (null, null);

  /// The one that was chosen of several with the typed number.
  String? _chosenId;

  /// Shows that the number is wrong after a try to save it.
  bool _checked = false;

  /// Ids of those marked here, the last one first.
  final _marked = <String>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _form.addListener(_onForm);
    for (final focus in _focuses) {
      focus.addListener(_showNext);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _form.dispose();
    _number.dispose();
    _numberFocus.dispose();
    super.dispose();
  }

  void _onForm() {
    setState(() {});
    final markedAs = (_form.reason, _form.date);
    if (markedAs == _markedAs) return;
    _markedAs = markedAs;
    // The first reason has only now brought the field.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _moveTo(_numberFocus);
    });
  }

  /// Safari does not open the keyboard for the app, but keeps an open one when
  /// the cursor goes on to another field.
  void _moveTo(FocusNode field) {
    if (appOpensKeyboard || _focuses.any((focus) => focus.hasFocus)) {
      field.requestFocus();
    }
  }

  /// Called while the keyboard opens.
  @override
  void didChangeMetrics() => _showNext();

  /// Scrolls what is pressed next above the keyboard: the number keyboard of an
  /// iPhone has no key for that. After the number of the animal it is the field
  /// for the weight: on a small phone the button would push the number itself
  /// out of sight.
  void _showNext() {
    if (!_focuses.any((focus) => focus.hasFocus)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_focuses.any((focus) => focus.hasFocus)) return;
      // Then one of them is pressed.
      if (_find(ref.read).herd.length > 1) return;
      final next = _numberFocus.hasFocus && _form.asksForKg
          ? _form.kgFocus.context
          : _saveButton.currentContext;
      final box = next?.findRenderObject();
      // With some room, so that a thumb does not hit the keyboard instead.
      box?.showOnScreen(rect: box.paintBounds.inflate(16));
    });
  }

  CalendarDate _date(CalendarDate today) => _form.date ?? today;

  /// The animals that the typed number can mean: those in the [herd], or else
  /// those that [left] it.
  ///
  /// They are looked for together. Otherwise the number of one that was just
  /// marked would mean another one in the herd with the same last digits.
  ({List<HerdEntry> herd, List<HerdEntry> left}) _find(
    T Function<T>(ProviderListenable<T> provider) read,
  ) {
    if (_number.text.trim().isEmpty) return (herd: const [], left: const []);
    final found = findByNumber([
      ...?read(herdProvider).value,
      ...?read(leftHerdProvider).value,
    ], _number.text);
    final herd = [
      for (final animal in found)
        if (animal.leftDate == null) animal,
    ];
    final chosen = [
      for (final animal in herd)
        if (animal.id == _chosenId) animal,
    ];
    return (
      herd: chosen.isEmpty ? herd : chosen,
      left: herd.isEmpty ? found : const [],
    );
  }

  /// Why [animal] cannot have left on the chosen day: it was not there yet.
  String? _tooEarly(
    AppLocalizations l10n,
    HerdEntry animal,
    CalendarDate today,
  ) {
    final came = earliestLeaving(
      birth: animal.birthDate,
      birthApprox: animal.birthApprox,
      purchase: animal.purchaseDate,
    );
    if (came == null || came <= _date(today)) return null;
    final day = formatDate(came);
    return [
      l10n.animalTitle(animal.tag),
      animal.purchaseDate == null
          ? l10n.bornOn(day)
          : '${l10n.importColumn('purchase_date')}: $day',
    ].join(' · ');
  }

  /// Whether [animal] can be marked. When it cannot, shows the wrong number.
  bool _check(HerdEntry? animal) {
    final l10n = AppLocalizations.of(context);
    final today = ref.read(todayProvider);
    if (animal != null && _tooEarly(l10n, animal, today) == null) return true;
    setState(() => _checked = true);
    showField(_numberFocus);
    return false;
  }

  /// The animal is only filled in: the person has to see which one it is.
  Future<void> _scan() async {
    final animal = await scanForAnimal(context);
    if (animal == null || !mounted) return;
    setState(() {
      _number.text = animal.tag;
      _chosenId = animal.id;
      _checked = false;
    });
    // The message about the last one lies over the button.
    hideToast(context);
    if (_form.asksForKg) _moveTo(_form.kgFocus);
  }

  /// The number of [animal] is ready.
  void _afterNumber(HerdEntry? animal) {
    if (!_form.asksForKg) {
      save(() => _mark(animal));
    } else if (_check(animal)) {
      _moveTo(_form.kgFocus);
    }
  }

  Future<void> _mark(HerdEntry? animal) async {
    if (!_check(animal)) return;
    final id = animal!.id;
    final entered = _form.read(ref.read(todayProvider));
    if (entered == null) return;
    final fields = [_number, _form.kg, _form.price];
    final typed = [for (final field in fields) field.text];
    final chosenId = _chosenId;
    // Before it is saved: the next number may be typed at once.
    setState(() {
      _number.clear();
      _form.clearNumbers();
      _chosenId = null;
      _checked = false;
    });
    _moveTo(_numberFocus);
    try {
      await ref
          .read(animalRepositoryProvider)
          .leave(
            id,
            date: entered.date,
            reason: entered.reason,
            kg: entered.kg,
            salePrice: entered.price,
          );
    } catch (_) {
      if (mounted && fields.every((field) => field.text.isEmpty)) {
        setState(() {
          for (final (i, field) in fields.indexed) {
            field.text = typed[i];
          }
          _chosenId = chosenId;
        });
      }
      rethrow;
    }
    if (!mounted) return;
    setState(
      () => _marked
        ..remove(id)
        ..insert(0, id),
    );
    showToast(context, AppLocalizations.of(context).doneLeft(animal.tag));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    // Reads the herd and the farm before a number is typed. When they come
    // later, the text about the animal grows and moves the next field down
    // under the keyboard.
    final withoutTag = ref.watch(herdCountsProvider)?.withoutTag ?? 0;
    final found = _find(ref.watch);
    final left = ref.watch(leftHerdProvider).value ?? const [];
    final byId = {for (final animal in left) animal.id: animal};
    final marked = [for (final id in _marked) ?byId[id]];
    return AppPage(
      title: l10n.markMany,
      backLabel: l10n.animalBackToHerd,
      slivers: [
        SliverToBoxAdapter(
          // All of it is a part of the fields: in a browser a tap outside of
          // them closes the keyboard.
          child: TextFieldTapRegion(
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  Text(l10n.leaveTitle, style: text.bodySmall),
                  LeaveReasonFields(
                    form: _form,
                    today: today,
                    first: firstDayAfter(null, today),
                  ),
                  if (_form.reason != null)
                    ..._numbers(
                      l10n,
                      today,
                      found.herd,
                      gone: found.left,
                      withoutTag: withoutTag,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (marked.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 8),
              child: Semantics(
                header: true,
                child: Text(
                  l10n.markedMany(marked.length),
                  style: text.titleMedium,
                ),
              ),
            ),
          ),
          SliverList.separated(
            itemCount: marked.length,
            itemBuilder: (_, index) => LeftRow(
              marked[index],
              // Over this screen, so that the marked ones are still here after
              // a mistake was corrected on the card.
              onTap: () => context.push(Routes.animal(marked[index].id)),
            ),
            separatorBuilder: (_, _) => const SizedBox(height: 8),
          ),
        ],
      ],
    );
  }

  List<Widget> _numbers(
    AppLocalizations l10n,
    CalendarDate today,
    List<HerdEntry> found, {
    required List<HerdEntry> gone,
    required int withoutTag,
  }) {
    final animal = found.singleOrNull;
    final tooEarly = animal == null ? null : _tooEarly(l10n, animal, today);
    final hint = found.length > 1
        ? l10n.scanSeveral
        : tooEarly ??
              parentHint(
                l10n,
                ref,
                _number.text,
                // It may be marked already.
                found.isEmpty ? gone.take(1).toList() : found,
                isTyping: true,
              );
    final isError =
        tooEarly != null ||
        found.isEmpty && (_checked || gone.isEmpty && hint != null);
    final typed = _number.text.trim();
    return [
      TagField(
        label: l10n.fieldTag,
        controller: _number,
        focusNode: _numberFocus,
        // A calf without a tag has a slash in its number, which is not among
        // the digits. It can die or get lost, but is not sold without a tag.
        keyboardType: !_form.asksForKg && withoutTag > 0
            ? TextInputType.datetime
            : TextInputType.number,
        helper: hint,
        error: !isError
            ? null
            : hint ??
                  (typed.isEmpty
                      ? l10n.errorTagEmpty
                      : l10n.errorTagUnknown(typed)),
        onChanged: () {
          setState(() {
            _checked = false;
            _chosenId = null;
          });
          // The message about the last one lies over the button.
          hideToast(context);
          // The text under the field moves the next ones down.
          _showNext();
        },
        onSubmitted: () => _afterNumber(animal),
        trailing: ScanButton(onPressed: _scan),
      ),
      if (found.length > 1)
        for (final animal in found)
          _Found(
            animal,
            onTap: () {
              setState(() => _chosenId = animal.id);
              _afterNumber(animal);
            },
          ),
      if (_form.asksForKg)
        LeaveNumberFields(
          form: _form,
          onSubmitted: () => save(() => _mark(animal)),
        ),
      FilledButton(
        key: _saveButton,
        onPressed: () => save(() => _mark(animal)),
        child: Text(l10n.leaveSubmit, textAlign: TextAlign.center),
      ),
    ];
  }
}

/// One of several animals with the typed number.
class _Found extends ConsumerWidget {
  const _Found(this.animal, {required this.onTap});

  final HerdEntry animal;
  final VoidCallback onTap;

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
      onTap: onTap,
    );
  }
}
