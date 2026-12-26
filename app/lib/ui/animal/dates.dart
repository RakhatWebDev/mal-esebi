import 'package:intl/intl.dart';

import '../../domain/age.dart';
import '../../domain/models/models.dart';

/// `25.12.2026`, the same in both languages.
String formatDate(CalendarDate date) =>
    '${'${date.day}'.padLeft(2, '0')}.'
    '${'${date.month}'.padLeft(2, '0')}.'
    '${'${date.year}'.padLeft(4, '0')}';

/// `март 2027`.
String formatMonth(CalendarDate month, String language) => DateFormat(
  'LLLL y',
  language,
).format(DateTime(month.year, month.month)).toLowerCase();

/// The earliest day on which something can have happened to an animal. [birth]
/// is null unless its exact date is known.
CalendarDate firstDayAfter(CalendarDate? birth, CalendarDate today) =>
    birth ?? CalendarDate(today.year - maxAgeYears, 1, 1);
