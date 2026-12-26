import 'package:app/ui/scan/scanned_code.dart';
import 'package:app/ui/scan/tag_camera.dart';
import 'package:flutter_test/flutter_test.dart';

const _bar = '39807112345678';
const _inzh = 'KZL112345678';

List<BarCode> _codes(List<String> texts, {bool isWhole = true}) => [
  for (final text in texts) (text: text, isWhole: isWhole),
];

void main() {
  group('readInzhFrom', () {
    for (final (text, inzh) in [
      (_bar, _inzh),
      ('398 07 1 12345678', _inzh),
      (_inzh, _inzh),
      ('kzl1 12345678', _inzh),
      ('12345678', null),
      ('39899112345678', null),
      ('4870001234567', null),
      ('', null),
    ]) {
      test('$text is $inzh', () => expect(readInzhFrom(text), inzh));
    }
  });

  group('isWrongInzh', () {
    for (final (text, isWrong) in [
      (_bar, false),
      (_inzh, false),
      ('KZL1 123456789', false),
      ('398 07 1 1234567', true),
      ('3980711234567890', true),
      ('39899112345678', true),
      ('KZL11234567', true),
      // Can be a serial number.
      ('398123456', false),
      ('12345678', false),
      ('0412/1', false),
      ('', false),
    ]) {
      test('$text: $isWrong', () => expect(isWrongInzh(text), isWrong));
    }
  });

  group('CodeChecker', () {
    late CodeChecker checker;
    setUp(() => checker = CodeChecker());

    test('believes a tag when it is read twice', () {
      expect(checker.add(_codes([_bar])), isNull);
      expect(
        checker.add(_codes([_bar])),
        isA<ScannedTag>().having((tag) => tag.inzh, 'inzh', _inzh),
      );
    });

    test('says it once', () {
      checker
        ..add(_codes([_bar]))
        ..add(_codes([_bar]));
      expect(checker.add(_codes([_bar])), isNull);
      checker.add(_codes(['39807187654321']));
      expect(checker.add(_codes(['39807187654321'])), isA<ScannedTag>());
      checker.add(_codes([_bar]));
      expect(checker.add(_codes([_bar])), isA<ScannedTag>());
    });

    test('does not believe a code that changes', () {
      expect(checker.add(_codes([_bar])), isNull);
      expect(checker.add(_codes(['39807112345679'])), isNull);
      expect(checker.add(_codes([_bar])), isNull);
    });

    test('waits while two tags are seen', () {
      for (var i = 0; i < 3; i++) {
        expect(checker.add(_codes([_bar, '39807187654321'])), isNull);
      }
    });

    test('takes the tag when there is another code too', () {
      checker.add(_codes(['4870001234567', _bar]));
      expect(checker.add(_codes([_bar, '4870001234567'])), isA<ScannedTag>());
    });

    test('tells a code that is not from a tag', () {
      expect(checker.add(_codes(['4870001234567'])), isNull);
      expect(checker.add(_codes(['4870001234567'])), isA<ScannedOther>());
    });

    test('says nothing about a part of a code', () {
      for (var i = 0; i < 3; i++) {
        expect(checker.add(_codes(['398071'], isWhole: false)), isNull);
      }
      checker.add(_codes([_bar], isWhole: false));
      expect(checker.add(_codes([_bar], isWhole: false)), isA<ScannedTag>());
    });
  });
}
