import 'package:app/domain/tags.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('order', () {
    test('a calf goes after its mother', () {
      final sorted = ['0413', '0412/10', '0412/2', '0412']..sort(compareTags);
      expect(sorted, ['0412', '0412/2', '0412/10', '0413']);
    });

    test('numbers by value, then tags with letters', () {
      final sorted = ['KZ2', '100', 'KZ10', '020', '3', 'kz1']
        ..sort(compareTags);
      expect(sorted, ['3', '020', '100', 'kz1', 'KZ2', 'KZ10']);
    });

    test('a list is sorted by the tags of its items', () {
      final animals = [(tag: '10', kg: 1), (tag: '9', kg: 2)];
      expect(sortedByTag(animals, (a) => a.tag).map((a) => a.kg), [2, 1]);
      expect(animals.first.tag, '10', reason: 'the source is not touched');
    });

    test('the same number with and without zeros has a fixed order', () {
      expect(compareTags('0412', '412'), isNegative);
      expect(compareTags('412', '0412'), isPositive);
      expect(compareTags('412', '412'), 0);
      expect(compareTags('0', '00'), isNegative);
    });

    test('a tag goes before its continuation', () {
      expect(compareTags('12', '12A'), isNegative);
      expect(compareTags('12A', '12'), isPositive);
    });

    test('numbers longer than 64 bits', () {
      expect(
        compareTags('99999999999999999998', '99999999999999999999'),
        isNegative,
      );
    });
  });

  group('range', () {
    test('keeps leading zeros', () {
      final tags = tagRange('0400', 120);
      expect(tags, hasLength(120));
      expect([tags.first, tags[1], tags.last], ['0400', '0401', '0519']);
    });

    test('grows by a digit when needed', () {
      expect(tagRange('98', 3), ['98', '99', '100']);
      expect(tagRange('098', 3), ['098', '099', '100']);
    });

    test('ignores spaces around the first tag', () {
      expect(tagRange(' 07 ', 1), ['07']);
    });

    test('long electronic tags stay exact', () {
      expect(tagRange('39800000000000000999', 2).last, '39800000000000001000');
    });

    test('refuses a first tag that is not a number', () {
      for (final bad in ['', ' ', 'A12', '12A', '-5', '1.5']) {
        expect(() => tagRange(bad, 1), throwsFormatException, reason: bad);
      }
    });

    test('refuses a count outside 1–300', () {
      expect(() => tagRange('1', 0), throwsRangeError);
      expect(() => tagRange('1', 301), throwsRangeError);
      expect(tagRange('1', 300), hasLength(300));
    });
  });
}
