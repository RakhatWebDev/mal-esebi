import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/find.dart';
import '../../domain/groups.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../animal/dates.dart';
import '../animal/month_dialog.dart';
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
import '../herd/herd_marks.dart';
import '../shell/app_page.dart';
import '../shell/router.dart';

/// Marks the month of calving for one animal after another: the month stays,
/// only the numbers are typed. The keyboard stays open all the time.
class MarkDueScreen extends ConsumerStatefulWidget {
  const MarkDueScreen({super.key});

  @override
  ConsumerState<MarkDueScreen> createState() => _MarkDueScreenState();
}

class _MarkDueScreenState extends ConsumerState<MarkDueScreen>
    with WidgetsBindingObserver, Saving {
  final _number = TextEditingController();
  final _numberFocus = FocusNode();
  final _saveButton = GlobalKey();
  CalendarDate? _month;

  /// Shows that the number is wrong after a try to save it.
  bool _checked = false;

  /// Ids of those marked here, the last one first.
  final _marked = <String>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _numberFocus.addListener(_showSaveButton);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _number.dispose();
    _numberFocus.dispose();
    super.dispose();
  }

  /// Called while the keyboard opens.
  @override
  void didChangeMetrics() => _showSaveButton();

  /// Scrolls the button above the keyboard: the number keyboard of an iPhone has
  /// no key that would save.
  void _showSaveButton() {
    if (!_numberFocus.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final button = _saveButton.currentContext?.findRenderObject();
      if (button == null || !_numberFocus.hasFocus) return;
      // Then one of them is pressed, not the button.
      if (_find(ref.read(herdProvider).value ?? const []).length > 1) return;
      // With some room, so that a thumb does not hit the keyboard instead.
      button.showOnScreen(rect: button.paintBounds.inflate(12));
    });
  }

  /// The females that the typed number can mean. When there are only males, one
  /// is given instead, to show what is wrong.
  List<HerdEntry> _find(Iterable<HerdEntry> herd) {
    if (_number.text.trim().isEmpty) return const [];
    final found = findByNumber(herd, _number.text);
    final females = [
      for (final animal in found)
        if (animal.sex == Sex.female) animal,
    ];
    return females.isEmpty ? found.take(1).toList() : females;
  }

  Future<void> _chooseMonth() async {
    final month = await chooseCalvingMonth(
      context,
      today: ref.read(todayProvider),
      chosen: _month,
    );
    if (month == null || !mounted) return;
    setState(() => _month = month);
    if (appOpensKeyboard) _numberFocus.requestFocus();
  }

  Future<void> _mark(HerdEntry? animal) async {
    if (animal == null || animal.sex == Sex.male) {
      setState(() => _checked = true);
      return showField(_numberFocus);
    }
    if (_month == null) await _chooseMonth();
    final month = _month;
    if (month == null || !mounted) return;
    final typed = _number.text;
    // Before it is saved: the next number may be typed at once.
    setState(() {
      _number.clear();
      _checked = false;
    });
    if (appOpensKeyboard || _numberFocus.hasFocus) _numberFocus.requestFocus();
    try {
      await ref.read(animalRepositoryProvider).setDueDate(animal.id, month);
    } catch (_) {
      if (mounted && _number.text.isEmpty) {
        setState(() => _number.text = typed);
      }
      rethrow;
    }
    if (!mounted) return;
    setState(
      () => _marked
        ..remove(animal.id)
        ..insert(0, animal.id),
    );
    final l10n = AppLocalizations.of(context);
    showToast(
      context,
      l10n.doneDue(animal.tag, formatMonth(month, l10n.localeName)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    // Read before a number is typed: the text about the animal has its group.
    // When it is added later, the text grows and moves the button down under
    // the keyboard.
    ref.watch(farmProvider);
    final herd = {
      for (final animal in ref.watch(herdProvider).value ?? <HerdEntry>[])
        animal.id: animal,
    };
    final found = _find(herd.values);
    final hint = found.length > 1
        ? l10n.scanSeveral
        : parentHint(l10n, ref, _number.text, found, isTyping: true);
    final isError = found.isEmpty && (_checked || hint != null);
    final marked = [for (final id in _marked) ?herd[id]];
    return AppPage(
      title: l10n.markMany,
      backLabel: l10n.duePlan,
      slivers: [
        SliverToBoxAdapter(
          // All of it is a part of the field: in a browser a tap outside of it
          // closes the keyboard.
          child: TextFieldTapRegion(
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  Text(l10n.dueLabel('other'), style: text.bodySmall),
                  OutlinedButton.icon(
                    onPressed: () => save(_chooseMonth),
                    icon: const Icon(Icons.calendar_today_outlined, size: 20),
                    label: Text(switch (_month) {
                      final month? => formatMonth(month, l10n.localeName),
                      null => l10n.dueChoose,
                    }),
                  ),
                  TagField(
                    label: l10n.fieldTag,
                    controller: _number,
                    focusNode: _numberFocus,
                    helper: hint,
                    error: !isError
                        ? null
                        : hint ??
                              (_number.text.trim().isEmpty
                                  ? l10n.errorTagEmpty
                                  : l10n.errorTagUnknown(_number.text.trim())),
                    onChanged: () {
                      setState(() => _checked = false);
                      // The message about the last one lies over the button.
                      hideToast(context);
                      // The text under the field moves it down.
                      _showSaveButton();
                    },
                    onSubmitted: () => save(() => _mark(found.singleOrNull)),
                  ),
                  if (found.length > 1)
                    for (final animal in found)
                      _Row(animal, onTap: () => save(() => _mark(animal))),
                  FilledButton(
                    key: _saveButton,
                    // The hint says that it is a bull.
                    onPressed: found.singleOrNull?.sex == Sex.male
                        ? null
                        : () => save(() => _mark(found.singleOrNull)),
                    child: Text(l10n.save),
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
                  // Of one that was marked by mistake nothing is expected.
                  l10n.markedMany(
                    marked.where((animal) => animal.dueDate != null).length,
                  ),
                  style: text.titleMedium,
                ),
              ),
            ),
          ),
          SliverList.separated(
            itemCount: marked.length,
            itemBuilder: (_, index) => _Row(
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
}

class _Row extends ConsumerWidget {
  const _Row(this.animal, {required this.onTap});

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
      details: [
        if (animal.dueDate case final due?) dueMark(l10n, due, today: today),
        animalDetails(l10n, animal, today: today),
      ].join(' · '),
      isExample: animal.isExample,
      onTap: onTap,
    );
  }
}
