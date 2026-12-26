import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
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

class _HayFormState extends ConsumerState<HayForm> with Saving {
  /// More than any farm has, and still fits the column on the server.
  static const _maxStockT = 99999.0;
  static const _maxBaleKg = 2000;

  // Every field shows what is saved, also when another phone changes it, until
  // a person changes the field here.
  final _tonnes = _Draft(max: _maxStockT, decimals: 1);
  final _bales = _Draft(max: _maxStockT);
  final _baleKg = _Draft(max: double.infinity);
  final _days = _Draft(max: 366);
  late bool _inBales;
  bool _isUnitChosen = false;
  CalendarDate? _feedingFrom;
  bool _isDayChosen = false;
  bool _isBaleKgChecked = false;

  @override
  void initState() {
    super.initState();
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
    _bales.showSaved(plan.hasStock ? plan.stockBales : null);
    _baleKg.showSaved(baleKg?.toDouble());
    _days.showSaved(plan.daysOnHay.toDouble());
    if (!_isUnitChosen) _inBales = baleKg != null;
    if (!_isDayChosen) _feedingFrom = plan.feedingFrom;
  }

  @override
  void dispose() {
    for (final draft in [_tonnes, _bales, _baleKg, _days]) {
      draft.text.dispose();
    }
    super.dispose();
  }

  /// The weight in the field, null when it is not a possible one.
  int? get _typedBaleKg => switch (_baleKg.number?.round()) {
    final kg? when kg >= 1 && kg <= _maxBaleKg => kg,
    _ => null,
  };

  Future<void> _save() async {
    if (_inBales && _typedBaleKg == null) {
      setState(() => _isBaleKgChecked = true);
      return;
    }
    FocusScope.of(context).unfocus();
    await _saveStock();
    await _saveWinter();
    if (!mounted) return;
    setState(() {
      for (final draft in _inBales ? [_tonnes] : [_bales, _baleKg]) {
        draft.text.clear(); // Was not saved.
      }
      for (final draft in [_tonnes, _bales, _baleKg, _days]) {
        draft.settle();
      }
      _isUnitChosen = _isDayChosen = _isBaleKgChecked = false;
    });
    showToast(context, AppLocalizations.of(context).doneSaved);
  }

  /// The stock is saved only when a person has typed it. What this phone has
  /// counted can be wrong: it may not know yet that animals were sold.
  Future<void> _saveStock() async {
    final hay = ref.read(hayRepositoryProvider);
    if (!_inBales) {
      final tonnes = _tonnes.typed;
      await hay.setBaleKg(null);
      if (tonnes != null) await hay.setStock(tonnes);
      return;
    }
    final baleKg = _typedBaleKg!;
    // With another weight the same bales are another stock.
    final bales =
        _bales.typed ?? (_baleKg.typed == null ? null : _bales.number);
    await hay.setBaleKg(baleKg);
    if (bales != null) {
      await hay.setStock((bales * baleKg / 1000).clamp(0, _maxStockT));
    }
  }

  Future<void> _saveWinter() async {
    final hay = ref.read(hayRepositoryProvider);
    final days = _days.typed?.round();
    final from = _isDayChosen ? _feedingFrom : null;
    // The new number of days is for the new winter, so its first day goes
    // first. But a winter that is already over is not changed any more, so it
    // has to begin with the right number.
    final isOver =
        from != null &&
        days != null &&
        from.addDays(days) <= ref.read(todayProvider);
    if (days != null && isOver) await hay.setDaysOnHay(days);
    if (from != null) await hay.setFeedingFrom(from);
    if (days != null && !isOver) await hay.setDaysOnHay(days);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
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
          if (_inBales)
            _Pair(
              _field(l10n.fieldBales, _bales, hint: '0'),
              _field(
                l10n.fieldBaleKg,
                _baleKg,
                error: _isBaleKgChecked && _typedBaleKg == null
                    ? l10n.errorBaleKg
                    : null,
              ),
            )
          else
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
          FilledButton(onPressed: () => save(_save), child: Text(l10n.save)),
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
        decimals: draft.decimals,
        hint: hint,
        error: error,
        textInputAction: TextInputAction.done,
        onChanged: (_) => setState(() => draft.isTyped = true),
      );
}

/// The number in a field: the saved one, or what a person has typed over it.
class _Draft {
  _Draft({required this.max, this.decimals = 0});

  /// A larger number is saved as this one.
  final double max;
  final int decimals;
  final text = TextEditingController();
  bool isTyped = false;
  double? _saved;

  double? get number => parseNumber(text.text)?.clamp(0, max).toDouble();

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
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(16) > 20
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
