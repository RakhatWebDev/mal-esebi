import 'package:intl/intl.dart';

/// `1 000,5`: numbers are written the same way in both languages.
String formatNumber(num value, {int decimals = 0}) =>
    (NumberFormat.decimalPattern('ru')
          ..minimumFractionDigits = 0
          ..maximumFractionDigits = decimals)
        .format(value);

/// An amount of hay without its unit: `1 500`, `5,4`, `0,03`. Small amounts
/// have more digits, so the hay of three cows is not rounded to nothing.
String formatTonnes(double tonnes) => formatNumber(
  tonnes,
  decimals: tonnes >= 10
      ? 0
      : tonnes >= 1
      ? 1
      : 2,
);

/// Reads a number that a person typed, with a comma or a dot.
///
/// Null when [text] is not a number. Negative numbers are not used in the app.
double? parseNumber(String text) {
  final compact = text.replaceAll(_spaces, '');
  if (!_number.hasMatch(compact)) return null;
  return double.parse(compact.replaceFirst(',', '.'));
}

final _spaces = RegExp(r'\s');
final _number = RegExp(r'^(\d+[.,]?\d*|[.,]\d+)$');
