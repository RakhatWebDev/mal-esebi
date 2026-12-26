import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/domain/movement.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  List<String> tags(Iterable<HerdEntry> animals) => [
    for (final animal in animals) animal.tag,
  ];
  final december = day('2026-12-01');

  test('who came and who left in a month', () {
    final month = movement(
      december,
      herd: [
        entry('1'),
        entry('2', born: '2020-01-01'),
        entry('4', born: '2026-12-31'),
        entry('3', born: '2026-12-01'),
        entry('5', born: '2024-01-01', bought: '2026-12-10'),
        entry('6', bought: '2026-12-02'),
      ],
      left: [
        entry('7', left: '2026-12-20'),
        entry('8', left: '2026-12-05'),
        entry('9', left: '2026-12-01', reason: LeftReason.slaughtered),
        entry('10', left: '2026-12-31', reason: LeftReason.died),
        entry('11', left: '2026-12-15', reason: LeftReason.lost),
        entry('12', left: '2026-11-30'),
        entry('13', left: '2027-01-01'),
      ],
    );
    expect(tags(month.born), ['3', '4'], reason: 'the earliest first');
    expect(tags(month.bought), ['6', '5']);
    expect(
      month.left.map((reason, animals) => MapEntry(reason, tags(animals))),
      {
        LeftReason.sold: ['8', '7'],
        LeftReason.slaughtered: ['9'],
        LeftReason.died: ['10'],
        LeftReason.lost: ['11'],
      },
    );
    expect((month.start, month.end), (8, 7));
  });

  test('any day of the month will do', () {
    final month = movement(
      day('2026-12-25'),
      herd: [
        entry('1', born: '2026-12-01'),
        entry('2', born: '2026-12-31'),
      ],
      left: [],
    );
    expect(month.born, hasLength(2));
  });

  test('on the same day the animals go by tag', () {
    final month = movement(
      december,
      herd: [
        entry('10', born: '2026-12-05'),
        entry('9', born: '2026-12-05'),
      ],
      left: [],
    );
    expect(tags(month.born), ['9', '10']);
  });

  // It was born on another farm.
  test('a bought animal is not counted as born', () {
    final herd = [entry('1', born: '2026-12-02', bought: '2026-12-20')];
    final same = movement(december, herd: herd, left: []);
    expect(same.born, isEmpty);
    expect(tags(same.bought), ['1']);

    final later = [entry('1', born: '2026-11-02', bought: '2026-12-20')];
    final before = movement(day('2026-11-01'), herd: later, left: []);
    expect(before.born, isEmpty);
    expect(before.end, 0);
  });

  test('one that came and left in the same month is in both', () {
    final month = movement(
      december,
      herd: [],
      left: [
        entry(
          '1',
          born: '2026-12-02',
          left: '2026-12-05',
          reason: LeftReason.died,
        ),
      ],
    );
    expect(tags(month.born), ['1']);
    expect(tags(month.left[LeftReason.died]!), ['1']);
    expect((month.start, month.end), (0, 0));
  });

  test('every reason is there, also without animals', () {
    final month = movement(december, herd: [], left: []);
    expect(month.left.keys, LeftReason.values);
    expect(month.left.values.every((animals) => animals.isEmpty), isTrue);
  });

  test('the numbers agree, and a month starts as the last one ended', () {
    final herd = [
      entry('1'),
      entry('2', born: '2026-10-05'),
      entry('3', born: '2026-01-05', bought: '2026-11-05'),
      entry('4', born: '2026-12-05'),
    ];
    final left = [
      entry('5', left: '2026-10-20'),
      entry('6', born: '2026-10-07', left: '2026-12-01'),
      entry('7', bought: '2026-11-07', left: '2026-11-07'),
      // Left before it came: one of the days is wrong.
      entry('8', born: '2026-12-08', left: '2026-11-20'),
    ];
    int? previousEnd;
    for (final month in [
      '2026-09-01',
      '2026-10-01',
      '2026-11-01',
      '2026-12-01',
    ]) {
      final m = movement(day(month), herd: herd, left: left);
      final gone = m.left.values.fold(
        0,
        (sum, animals) => sum + animals.length,
      );
      expect(
        m.start + m.born.length + m.bought.length - gone,
        m.end,
        reason: month,
      );
      expect(m.start, previousEnd ?? m.start, reason: month);
      previousEnd = m.end;
    }
    expect(previousEnd, herd.length, reason: 'the herd of today');
  });
}
