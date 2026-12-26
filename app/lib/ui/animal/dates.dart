import '../../domain/models/models.dart';

/// `25.12.2026`, the same in both languages.
String formatDate(CalendarDate date) =>
    '${'${date.day}'.padLeft(2, '0')}.'
    '${'${date.month}'.padLeft(2, '0')}.'
    '${'${date.year}'.padLeft(4, '0')}';
