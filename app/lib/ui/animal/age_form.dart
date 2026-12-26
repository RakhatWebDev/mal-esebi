import 'package:material_ui/material_ui.dart';

import '../../domain/age.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/app_card.dart';
import '../common/number_field.dart';
import '../common/numbers.dart';
import '../common/theme.dart';
import 'choice.dart';
import 'date_field.dart';

/// When an animal was born, and whether that is only known roughly.
typedef Birth = ({CalendarDate? date, bool approx});

/// What is entered in [AgeFields].
class AgeForm extends ChangeNotifier {
  /// With [from], starts with the age that an animal already has.
  AgeForm({this.from, required CalendarDate today}) {
    final date = from?.date;
    if (from == null || date == null) return;
    if (from!.approx) {
      final months = ageMonths(date, today);
      _byHand = true;
      years.text = '${months ~/ 12}';
      this.months.text = '${months % 12}';
      _shownYears = years.text;
      _shownMonths = this.months.text;
    } else {
      _date = date;
    }
  }

  final Birth? from;
  final years = TextEditingController();
  final months = TextEditingController();
  final yearsFocus = FocusNode();

  /// The age as it was shown at first.
  String? _shownYears;
  String? _shownMonths;

  bool get byHand => _byHand;
  bool _byHand = false;
  set byHand(bool value) {
    _byHand = value;
    _hasError = false;
    notifyListeners();
  }

  /// The date of birth that is shown now, null when only the age is.
  CalendarDate? get exactDate => _byHand ? null : _date;

  CalendarDate? get date => _date;
  CalendarDate? _date;
  set date(CalendarDate? value) {
    _date = value;
    notifyListeners();
  }

  bool get hasError => _hasError;
  bool _hasError = false;

  void typed() {
    if (!_hasError) return;
    _hasError = false;
    notifyListeners();
  }

  /// Null when the age is not possible. The fields then say so.
  Birth? read(CalendarDate today) {
    final entered = _byHand ? _readByHand(today) : (date: _date, approx: false);
    if (entered == null) {
      _hasError = true;
      notifyListeners();
      return null;
    }
    // The other way of entering was opened but not used.
    final from = this.from;
    if (entered.date == null && from?.date != null && from!.approx != _byHand) {
      return from;
    }
    return entered;
  }

  Birth? _readByHand(CalendarDate today) {
    // Months are full, so computing the date again would move it.
    if (years.text == _shownYears && months.text == _shownMonths) return from;
    try {
      final date = birthFromApproxAge(
        years: parseNumber(years.text) ?? 0,
        months: parseNumber(months.text) ?? 0,
        today: today,
      );
      return (date: date, approx: date != null);
    } on RangeError {
      return null;
    }
  }

  @override
  void dispose() {
    years.dispose();
    months.dispose();
    yearsFocus.dispose();
    super.dispose();
  }
}

/// The age by the date of birth or typed by hand.
class AgeFields extends StatelessWidget {
  const AgeFields({super.key, required this.form, required this.today});

  final AgeForm form;
  final CalendarDate today;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: form,
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      final text = Theme.of(context).textTheme;
      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Text(l10n.ageLabel, style: text.titleMedium),
            Choice(
              options: {false: l10n.ageByDate, true: l10n.ageByHand},
              chosen: form.byHand,
              onChosen: (byHand) => form.byHand = byHand,
            ),
            if (form.byHand) ..._byHand(l10n, text) else _byDate(context, l10n),
          ],
        ),
      );
    },
  );

  Widget _byDate(BuildContext context, AppLocalizations l10n) => Row(
    crossAxisAlignment: CrossAxisAlignment.end,
    spacing: 8,
    children: [
      Expanded(
        child: DateField(
          label: l10n.ageByDate,
          date: form.date,
          today: today,
          first: CalendarDate(today.year - maxAgeYears, 1, 1),
          onChanged: (date) => form.date = date,
          onCleared: () => form.date = null,
        ),
      ),
      // Newborns are added most often.
      if (form.date == null)
        OutlinedButton(
          onPressed: () => form.date = today,
          child: Text(MaterialLocalizations.of(context).currentDateLabel),
        ),
    ],
  );

  List<Widget> _byHand(AppLocalizations l10n, TextTheme text) => [
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Expanded(
          child: NumberField(
            label: l10n.fieldYears,
            controller: form.years,
            focusNode: form.yearsFocus,
            onChanged: (_) => form.typed(),
          ),
        ),
        Expanded(
          child: NumberField(
            label: l10n.fieldMonths,
            controller: form.months,
            decimals: 0,
            onChanged: (_) => form.typed(),
          ),
        ),
      ],
    ),
    // Under both fields: it does not fit under one of them.
    if (form.hasError)
      Semantics(
        liveRegion: true,
        child: Text(
          l10n.errorAge,
          style: text.bodyMedium!.copyWith(color: AppColors.danger),
        ),
      ),
    Text(l10n.ageByHandHint, style: text.bodySmall),
  ];
}
