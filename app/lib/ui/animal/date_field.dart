import 'package:material_ui/material_ui.dart';

import '../../domain/models/models.dart';
import '../common/theme.dart';
import 'dates.dart';

/// A day that is chosen in the calendar.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.date,
    required this.today,
    required this.first,
    this.last,
    required this.onChanged,
    this.onCleared,
  });

  final String label;
  final CalendarDate? date;
  final CalendarDate today;

  /// The earliest day in the calendar.
  final CalendarDate first;

  /// The latest day in the calendar, [today] if it is not given.
  final CalendarDate? last;
  final ValueChanged<CalendarDate> onChanged;

  /// Shows a button that empties the field.
  final VoidCallback? onCleared;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final date = this.date;
    final words = MaterialLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        ExcludeSemantics(child: Text(label, style: text.bodySmall)),
        Stack(
          alignment: AlignmentDirectional.centerEnd,
          children: [
            Semantics(
              button: true,
              label: label,
              child: Material(
                color: AppColors.card,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.lineStrong),
                ),
                child: InkWell(
                  onTap: () => _choose(context),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: 50,
                      minWidth: double.infinity,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        spacing: 8,
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 20,
                            color: AppColors.muted,
                          ),
                          Expanded(
                            child: Text(
                              date == null ? '' : formatDate(date),
                              style: text.labelLarge,
                            ),
                          ),
                          if (_canClear) const SizedBox(width: 36),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (_canClear)
              IconButton(
                tooltip: words.clearButtonTooltip,
                onPressed: onCleared,
                icon: const Icon(Icons.close),
              ),
          ],
        ),
      ],
    );
  }

  bool get _canClear => date != null && onCleared != null;

  Future<void> _choose(BuildContext context) async {
    // The keyboard would cover the calendar and come back after it.
    FocusScope.of(context).unfocus();
    final date = this.date;
    final last = this.last ?? today;
    final chosen = await showDatePicker(
      context: context,
      initialDate: _toLocal(date ?? today),
      currentDate: _toLocal(today),
      // An older date can come from another phone.
      firstDate: _toLocal(date != null && date < first ? date : first),
      // And a later one from a phone with a wrong clock.
      lastDate: _toLocal(date != null && date > last ? date : last),
    );
    if (chosen != null) {
      onChanged(CalendarDate(chosen.year, chosen.month, chosen.day));
    }
  }

  static DateTime _toLocal(CalendarDate date) =>
      DateTime(date.year, date.month, date.day);
}
