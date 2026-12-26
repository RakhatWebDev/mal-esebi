import 'package:app/domain/inzh.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('the number of a barcode', () {
    test('of the farm', () {
      expect(inzhFromBarcode('39807112345678'), 'KZL112345678');
      expect(inzhFromBarcode('39807212345678'), 'KZL212345678');
    });

    test('with nine digits at the end', () {
      expect(inzhFromBarcode('398071123456789'), 'KZL1123456789');
    });

    test('keeps the zeros of the serial number', () {
      expect(inzhFromBarcode('39807100000042'), 'KZL100000042');
    });

    test('ignores spaces', () {
      expect(inzhFromBarcode(' 398 07 1 12345678\n'), 'KZL112345678');
    });

    // docs/02-TZ.md §2.2.
    const regions = {
      '01': 'C',
      '02': 'B',
      '03': 'D',
      '04': 'E',
      '05': 'F',
      '06': 'H',
      '07': 'L',
      '08': 'P',
      '09': 'M',
      '10': 'N',
      '11': 'R',
      '12': 'S',
      '13': 'T',
      '14': 'X',
      '15': 'A',
      '16': 'Z',
      '17': 'Y',
      '18': 'Q',
      '19': 'J',
      '20': 'U',
    };
    for (final MapEntry(key: code, value: letter) in regions.entries) {
      test('of the region $code', () {
        expect(inzhFromBarcode('398${code}112345678'), 'KZ${letter}112345678');
      });
    }

    for (final (code, why) in [
      ('', 'nothing'),
      ('4870001234567', 'something from a shop'),
      ('3980711234567', 'too short'),
      ('3980711234567890', 'too long'),
      ('39900112345678', 'another country'),
      ('39800112345678', 'no such region'),
      ('39821112345678', 'no such region'),
      ('39807312345678', 'a horse'),
      ('3980711234567A', 'a letter'),
      ('https://qr.kz/39807112345678', 'a link'),
    ]) {
      test('is not there: $why', () => expect(inzhFromBarcode(code), isNull));
    }
  });
}
