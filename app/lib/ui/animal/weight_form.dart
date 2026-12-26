import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../data/repositories/weighing_repository.dart';
import '../../domain/age.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/above_keyboard.dart';
import '../common/app_card.dart';
import '../common/clock.dart';
import '../common/number_field.dart';
import '../common/numbers.dart';
import '../common/saving.dart';
import '../common/toast.dart';
import 'date_field.dart';
import 'show_field.dart';

/// Adds a weighing on the farm scales to one animal.
class WeightForm extends ConsumerStatefulWidget {
  const WeightForm(this.animal, {super.key});

  final Animal animal;

  @override
  ConsumerState<WeightForm> createState() => _WeightFormState();
}

class _WeightFormState extends ConsumerState<WeightForm> with Saving {
  final _kg = TextEditingController();
  final _kgFocus = FocusNode();

  /// Null means the last day.
  CalendarDate? _date;
  bool _hasError = false;

  /// The last day on which the animal can have been weighed. Today, also after
  /// midnight, unless it left the herd.
  CalendarDate _lastDay(CalendarDate today) => widget.animal.leftDate ?? today;

  @override
  void dispose() {
    _kg.dispose();
    _kgFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final last = _lastDay(ref.watch(todayProvider));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(l10n.weightAdd, style: Theme.of(context).textTheme.titleMedium),
          NumberField(
            label: l10n.fieldKg,
            controller: _kg,
            focusNode: _kgFocus,
            error: _hasError ? l10n.errorKg : null,
            onChanged: (_) => setState(() => _hasError = false),
            onSubmitted: () => save(_add),
          ),
          DateField(
            label: l10n.fieldDate,
            date: _date ?? last,
            today: last,
            first: CalendarDate(last.year - maxAgeYears, 1, 1),
            onChanged: (date) => setState(() => _date = date),
          ),
          AboveKeyboard(
            fields: [_kgFocus],
            child: FilledButton(
              onPressed: () => save(_add),
              child: Text(l10n.weighSave),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    final kg = parseNumber(_kg.text) ?? 0;
    final CalendarDate date = _date ?? _lastDay(ref.read(todayProvider));
    try {
      await ref
          .read(weighingRepositoryProvider)
          .add(widget.animal.id, WeighingDraft(date: date, kg: kg));
    } on InvalidWeightException {
      if (!mounted) return;
      setState(() => _hasError = true);
      showField(_kgFocus);
      return;
    }
    if (!mounted) return;
    setState(() {
      _kg.clear();
      _date = null;
    });
    _kgFocus.unfocus();
    showToast(
      context,
      l10n.doneWeighed(widget.animal.tag, formatNumber(kg, decimals: 1)),
    );
  }
}
