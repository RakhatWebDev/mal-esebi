import 'package:app/domain/tagging.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  group('the deadline', () {
    // 14 working days after the calf is 7 days old.
    for (final (born, deadline, why) in [
      // 7 days old on Friday, 11 December; one more week ends on the 18th.
      ('2026-12-04', '2026-12-31', 'three weekends do not count'),
      ('2026-12-07', '2027-01-01', '7 days old on a Monday'),
      ('2026-12-05', '2026-12-31', '7 days old on a Saturday'),
      ('2026-12-06', '2026-12-31', '7 days old on a Sunday'),
      ('2028-02-20', '2028-03-16', 'a leap year'),
    ]) {
      test('$born: $why', () => expect(tagDeadline(day(born)), day(deadline)));
    }
  });

  group('a tag is due', () {
    test('from the day the animal is 7 days old', () {
      final calf = entry('0412/1', born: '2026-12-18', noTag: true);
      expect(tagDue(calf, day('2026-12-24')), isFalse);
      expect(tagDue(calf, day('2026-12-25')), isTrue);
    });

    test('at once when the date of birth is unknown', () {
      expect(tagDue(entry('0412/1', noTag: true), today), isTrue);
    });

    test('only while there is no official one', () {
      expect(tagDue(entry('0412', born: '2026-01-01'), today), isFalse);
      expect(tagDue(entry('0412'), today), isFalse);
    });
  });

  group('a temporary number', () {
    test('is the tag of the mother with the first free number', () {
      final herd = [entry('0412'), entry('0413/1', noTag: true)];
      expect(temporaryTag('0412', herd), '0412/1');
      expect(
        temporaryTag(' 0412 ', [...herd, entry('0412/1', noTag: true)]),
        '0412/2',
      );
    });

    test('fills a gap', () {
      final herd = [entry('0412/1'), entry('0412/3')];
      expect(temporaryTag('0412', herd), '0412/2');
    });

    test('is left to the person when there is no mother', () {
      expect(temporaryTag('', []), isNull);
      expect(temporaryTag('  ', []), isNull);
    });
  });
}
