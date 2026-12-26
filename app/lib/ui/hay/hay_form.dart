import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/repositories/hay_repository.dart';
import '../../domain/hay.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../animal/choice.dart';
import '../animal/date_field.dart';
import '../animal/saving.dart';
import '../common/app_card.dart';
import '../common/clock.dart';
import '../common/number_field.dart';
import '../common/numbers.dart';
import '../common/toast.dart';
import 'large_text.dart';

/// The stock and the winter, saved with a button.
///
/// Not while they are typed: a saved stock is what there is today, so typing
/// the old number again would bring back the hay that was eaten. And with the
/// first digit of 40 days the winter would be over, and stay so.
class HayForm extends ConsumerStatefulWidget {
  const HayForm({super.key, required this.plan, required this.baleKg});

  final HayPlan plan;

  /// Null while the stock is kept in tonnes.
  final int? baleKg;

  @override
  ConsumerState<HayForm> createState() => _HayFormState();
}

class _HayFormState extends ConsumerState<HayForm>
    with WidgetsBindingObserver, Saving {
  /// More than any farm has, and still fits the column on the server.
  static const _maxStockT = 99999.0;
  static const _maxBaleKg = 2000;

  // Every field shows what is saved, also when another phone changes it, until
  // a person changes the field here.
  final _tonnes = _Draft(max: _maxStockT, decimals: 1);
  final _bales = _Draft(max: _maxStockT);
  final _baleKg = _Draft(min: 1);
  // Without a day on hay there was no winter, and all that was eaten would be
  // in the stock again.
  final _days = _Draft(min: 1, max: 366);
  late final _drafts = [_tonnes, _bales, _baleKg, _days];
  final _saveButton = GlobalKey();
  late bool _inBales;
  bool _isUnitChosen = false;
  CalendarDate? _feedingFrom;
  bool _isDayChosen = false;
  bool _isBaleKgChecked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    for (final draft in _drafts) {
      draft.focus.addListener(_showSaveButton);
    }
    _showSaved();
  }

  @override
  void didUpdateWidget(HayForm old) {
    super.didUpdateWidget(old);
    _showSaved();
  }

  void _showSaved() {
    final HayForm(:plan, :baleKg) = widget;
    _tonnes.showSaved(plan.hasStock ? plan.stockT : null);
    _baleKg.showSaved(baleKg?.toDouble());
    _showSavedBales();
    _days.showSaved(plan.daysOnHay.toDouble());
    // Another phone must not take away the field with a typed number.
    final isStockTyped = [_tonnes, _bales, _baleKg].any((it) => it.isTyped);
    if (!_isUnitChosen && !isStockTyped) _inBales = baleKg != null;
    if (!_isDayChosen) _feedingFrom = plan.feedingFrom;
  }

  /// Follows the weight while it is typed: the tonnes stay as they are, and
  /// only a typed number of bales changes them.
  void _showSavedBales() {
    final kg = _typedBaleKg;
    _bales.showSaved(
      kg != null && widget.plan.hasStock
          ? widget.plan.stockT * 1000 / kg
          : null,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final draft in _drafts) {
      draft.text.dispose();
      draft.focus.dispose();
    }
    super.dispose();
  }

  /// Called while the keyboard opens.
  @override
  void didChangeMetrics() => _showSaveButton();

  /// Scrolls the button above the keyboard while a number is typed: the ✓ on
  /// the number keyboard of an iPhone closes it and saves nothing.
  void _showSaveButton() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_drafts.any((draft) => draft.focus.hasFocus)) return;
      final button = _saveButton.currentContext?.findRenderObject();
      // With some room, so that a thumb does not hit the keyboard instead.
      button?.showOnScreen(rect: button.paintBounds.inflate(12));
    });
  }

  /// The weight in the field, null when it is not a possible one.
  int? get _typedBaleKg => switch (_baleKg.number?.round()) {
    final kg? when kg <= _maxBaleKg => kg,
    _ => null,
  };

  Future<void> _save() async {
    if (_inBales && _typedBaleKg == null) {
      setState(() => _isBaleKgChecked = true);
      return;
    }
    FocusScope.of(context).unfocus();
    final hay = ref.read(hayRepositoryProvider);
    await _saveStock(hay);
    await _saveWinter(hay);
    if (!mounted) return;
    setState(() {
      for (final draft in _inBales ? [_tonnes] : [_bales, _baleKg]) {
        draft.text.clear(); // Was not saved.
      }
      for (final draft in _drafts) {
        draft.settle();
      }
      // When all of it was saved before, the phone tells nothing new.
      if (!_isUnitChosen) _inBales = widget.baleKg != null;
      _feedingFrom = widget.plan.feedingFrom;
      _isUnitChosen = _isDayChosen = _isBaleKgChecked = false;
    });
    // Back to the answer, which stands over the form.
    unawaited(
      Scrollable.of(context).position.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      ),
    );
    showToast(context, AppLocalizations.of(context).doneSaved);
  }

  /// The stock is saved only when a person has typed it. What this phone has
  /// counted can be wrong: it may not know yet that animals were sold.
  Future<void> _saveStock(HayRepository hay) async {
    final baleKg = _inBales ? _typedBaleKg : null;
    final stock = baleKg == null
        ? _tonnes.typed
        : switch (_bales.typed) {
            final bales? => math.min(bales * baleKg / 1000, _maxStockT),
            null => null,
          };
    // Tonnes alone do not undo the bales that another phone has chosen.
    if (_inBales || _isUnitChosen) await hay.setBaleKg(baleKg);
    if (stock != null) await hay.setStock(stock);
  }

  /// The days alone never change a winter that is over, so they are given with
  /// the first day only when that is another one.
  Future<void> _saveWinter(HayRepository hay) async {
    final days = _days.typed?.round();
    if (_isDayChosen && _feedingFrom != widget.plan.feedingFrom) {
      await hay.setFeedingFrom(_feedingFrom, days: days);
    } else if (days != null) {
      await hay.setDaysOnHay(days);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    // A stock that was typed yesterday and not saved is not today's.
    ref.listen(todayProvider, (_, _) {
      setState(() {
        _tonnes.isTyped = _bales.isTyped = false;
        _showSaved();
      });
    });
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Choice(
            options: {
              true: l10n.hayStockUnit('bales'),
              false: l10n.hayStockUnit('tonnes'),
            },
            chosen: _inBales,
            onChosen: (inBales) => setState(() {
              _inBales = inBales;
              _isUnitChosen = true;
            }),
          ),
          if (_inBales) ...[
            _field(l10n.fieldBales, _bales, hint: '0'),
            _field(
              l10n.fieldBaleKg,
              _baleKg,
              error: _isBaleKgChecked && _typedBaleKg == null
                  ? l10n.errorBaleKg
                  : null,
            ),
          ] else
            _field(l10n.fieldStock, _tonnes, hint: '0'),
          _Pair(
            DateField(
              label: l10n.fieldFeedingFrom,
              date: _feedingFrom,
              today: today,
              first: today.addDays(-365),
              last: today.addDays(365),
              onChanged: (day) => setState(() {
                _feedingFrom = day;
                _isDayChosen = true;
              }),
            ),
            _field(l10n.fieldDaysOnHay, _days),
          ),
          FilledButton(
            key: _saveButton,
            onPressed: () => save(_save),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, _Draft draft, {String? hint, String? error}) =>
      NumberField(
        // The fields for bales and for tonnes stand in the same place.
        key: ObjectKey(draft),
        label: label,
        controller: draft.text,
        focusNode: draft.focus,
        decimals: draft.decimals,
        hint: hint,
        error: error,
        textInputAction: TextInputAction.done,
        onChanged: (_) => setState(() {
          draft.isTyped = true;
          if (draft == _baleKg) _showSavedBales();
        }),
      );
}

/// The number in a field: the saved one, or what a person has typed over it.
class _Draft {
  _Draft({this.min = 0, this.max = double.infinity, this.decimals = 0});

  /// A smaller number is the same as an empty field.
  final double min;

  /// A larger number is saved as this one.
  final double max;
  final int decimals;
  final text = TextEditingController();
  final focus = FocusNode();
  bool isTyped = false;
  double? _saved;

  double? get number => switch (parseNumber(text.text)) {
    final number? when number >= min => math.min(number, max),
    _ => null,
  };

  /// Null when there is nothing to save. An emptied field keeps the number
  /// from before.
  double? get typed => isTyped ? number : null;

  void showSaved(double? saved) {
    _saved = saved;
    if (!isTyped) _show(saved);
  }

  /// After [typed] is saved. Shows it until the phone gives the saved number.
  void settle() {
    _show(typed ?? _saved);
    isTyped = false;
  }

  void _show(double? number) {
    final shown = number == null
        ? ''
        : formatNumber(number, decimals: decimals);
    // The same text again would move the cursor.
    if (text.text != shown) text.text = shown;
  }
}

/// Two fields side by side, or one under another when the text is enlarged.
class _Pair extends StatelessWidget {
  const _Pair(this.first, this.second);

  /// Gets more room.
  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => hasLargeText(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [first, second],
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 12,
          children: [
            Expanded(flex: 3, child: first),
            Expanded(flex: 2, child: second),
          ],
        );
}
