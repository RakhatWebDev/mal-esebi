import 'package:material_ui/material_ui.dart';

import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/number_field.dart';
import '../common/numbers.dart';
import 'choice.dart';
import 'date_field.dart';
import 'show_field.dart';

/// What a person entered about an animal that left the herd.
typedef Leaving = ({
  LeftReason reason,
  CalendarDate date,
  double? kg,
  int? price,
});

/// The earliest day on which an animal can have left the herd. Null when it is
/// not known since when it is there.
CalendarDate? earliestLeaving({
  required CalendarDate? birth,
  required bool birthApprox,
  required CalendarDate? purchase,
}) => purchase ?? (birthApprox ? null : birth);

/// What is entered in [LeaveReasonFields] and [LeaveNumberFields].
class LeaveForm extends ChangeNotifier {
  LeaveForm();

  /// Starts with what is known about an [animal] that left before. Its weight
  /// is corrected in the history of its weighings.
  LeaveForm.of(Animal animal)
    : _reason = animal.leftReason,
      _date = animal.leftDate,
      _canWeigh = false {
    price.text = '${animal.salePrice ?? ''}';
  }

  final kg = TextEditingController();
  final price = TextEditingController();
  final kgFocus = FocusNode();
  final priceFocus = FocusNode();
  bool _canWeigh = true;

  /// Null until a person chooses: a wrong reason is worse than one more touch.
  LeftReason? get reason => _reason;
  LeftReason? _reason;
  set reason(LeftReason? value) {
    _reason = value;
    _wrongKg = _wrongPrice = false;
    notifyListeners();
  }

  /// Null is today, also after midnight.
  CalendarDate? get date => _date;
  CalendarDate? _date;
  set date(CalendarDate? value) {
    _date = value;
    notifyListeners();
  }

  bool get asksForKg =>
      _canWeigh &&
      (_reason == LeftReason.sold || _reason == LeftReason.slaughtered);
  bool get asksForPrice => _reason == LeftReason.sold;

  bool get wrongKg => _wrongKg;
  bool _wrongKg = false;
  bool get wrongPrice => _wrongPrice;
  bool _wrongPrice = false;

  void typed() {
    if (!_wrongKg && !_wrongPrice) return;
    _wrongKg = _wrongPrice = false;
    notifyListeners();
  }

  /// Null when no reason is chosen or a number is not possible. The field with
  /// the mistake then says so. Both numbers can be left out.
  Leaving? read(CalendarDate today) {
    final reason = _reason;
    if (reason == null) return null;
    final kg = asksForKg ? parseNumber(this.kg.text) : null;
    final price = asksForPrice ? parseNumber(this.price.text) : null;
    _wrongKg =
        asksForKg &&
        this.kg.text.isNotEmpty &&
        !(kg != null && kg > 0 && kg < Weighing.maxKg);
    _wrongPrice =
        asksForPrice &&
        this.price.text.isNotEmpty &&
        !(price != null && price <= _maxPrice);
    notifyListeners();
    if (_wrongKg || _wrongPrice) {
      showField(_wrongKg ? kgFocus : priceFocus);
      return null;
    }
    return (
      reason: reason,
      date: _date ?? today,
      kg: kg,
      price: price?.toInt(),
    );
  }

  /// Empties the numbers for the next animal. The reason and the day stay.
  void clearNumbers() {
    kg.clear();
    price.clear();
    typed();
  }

  @override
  void dispose() {
    kg.dispose();
    price.dispose();
    kgFocus.dispose();
    priceFocus.dispose();
    super.dispose();
  }

  /// The server does not take a larger number.
  static const _maxPrice = 0x7fffffff;
}

/// Why the animal left, and when. The day is asked once the reason is chosen.
class LeaveReasonFields extends StatelessWidget {
  const LeaveReasonFields({
    super.key,
    required this.form,
    required this.today,
    required this.first,
  });

  final LeaveForm form;
  final CalendarDate today;

  /// The earliest day in the calendar.
  final CalendarDate first;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: form,
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          // Four in a row do not fit.
          for (final pair in const [
            [LeftReason.sold, LeftReason.slaughtered],
            [LeftReason.died, LeftReason.lost],
          ])
            Choice<LeftReason?>(
              options: {
                for (final reason in pair) reason: l10n.leftReason(reason.code),
              },
              chosen: form.reason,
              onChosen: (reason) => form.reason = reason,
            ),
          if (form.reason != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: DateField(
                label: l10n.fieldDate,
                date: form.date ?? today,
                today: today,
                first: first,
                onChanged: (date) => form.date = date == today ? null : date,
              ),
            ),
        ],
      );
    },
  );
}

/// The weight and the price, when they are asked for this reason.
class LeaveNumberFields extends StatelessWidget {
  const LeaveNumberFields({
    super.key,
    required this.form,
    required this.onSubmitted,
  });

  final LeaveForm form;

  /// The key of the keyboard was pressed in the last of the fields.
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: form,
    builder: (context, _) {
      final l10n = AppLocalizations.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (form.asksForKg)
            NumberField(
              key: const ValueKey('kg'),
              label: l10n.fieldFirstWeight,
              controller: form.kg,
              focusNode: form.kgFocus,
              // Not «done», which closes the keyboard.
              textInputAction: TextInputAction.next,
              error: form.wrongKg ? l10n.errorKg : null,
              onChanged: (_) => form.typed(),
              onSubmitted: form.asksForPrice
                  ? form.priceFocus.requestFocus
                  : onSubmitted,
            ),
          if (form.asksForPrice)
            NumberField(
              key: const ValueKey('price'),
              label: l10n.fieldSalePrice,
              controller: form.price,
              focusNode: form.priceFocus,
              decimals: 0,
              textInputAction: TextInputAction.next,
              error: form.wrongPrice ? l10n.errorPrice : null,
              onChanged: (_) => form.typed(),
              onSubmitted: onSubmitted,
            ),
        ],
      );
    },
  );
}
