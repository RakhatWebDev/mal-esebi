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

/// The earliest day on which something can have happened to [animal].
CalendarDate firstDayOf(Animal animal, CalendarDate today) =>
    switch (animal.birthDate) {
      final birth? when !animal.birthApprox => birth,
      _ => CalendarDate(today.year - maxAgeYears, 1, 1),
    };
