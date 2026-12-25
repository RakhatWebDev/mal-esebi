import 'package:app/ui/common/numbers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatNumber', () {
    for (final (value, decimals, shown) in [
      (0, 0, '0'),
      (412, 1, '412'),
      (412.5, 1, '412,5'),
      (412.54, 1, '412,5'),
      (1000, 0, '1\u00a0000'),
      (1000.5, 1, '1\u00a0000,5'),
      (1234567, 0, '1\u00a0234\u00a0567'),
      (0.65, 2, '0,65'),
      (-5.25, 1, '-5,3'),
    ]) {
      test('$value with up to $decimals decimals is "$shown"', () {
        expect(formatNumber(value, decimals: decimals), shown);
      });
    }
  });

  group('formatTonnes', () {
    for (final (value, shown) in [
      (1500.0, '1\u00a0500'),
      (80.5, '81'),
      (10.04, '10'),
      (5.44, '5,4'),
      (1.0, '1'),
      (0.4, '0,4'),
      (0.03, '0,03'),
      (0.0, '0'),
    ]) {
      test('$value is "$shown"', () => expect(formatTonnes(value), shown));
    }
  });

  group('parseNumber', () {
    for (final (text, value) in [
      ('412', 412.0),
      ('412,5', 412.5),
      ('412.5', 412.5),
      ('1\u00a0000,5', 1000.5),
      ('1 000,5', 1000.5),
      (' 7 ', 7.0),
      (',5', 0.5),
      ('5,', 5.0),
      ('', null),
      (' ', null),
      (',', null),
      ('abc', null),
      ('1,2,3', null),
      ('1e3', null),
      ('NaN', null),
      ('-5', null),
    ]) {
      test('"$text" is $value', () => expect(parseNumber(text), value));
    }
  });
}
