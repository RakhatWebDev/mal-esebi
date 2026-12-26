import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/herd.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/domain/tagging.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  final herd = [
    entry('1200'),
    entry('0412', born: '2025-06-01', approx: true),
    entry('77', sex: Sex.male, born: '2026-06-01', weighed: null),
    entry('9', species: Species.sheep, weighed: '2026-11-24'),
    entry('KZ-12', sex: Sex.male, example: true),
  ];
  // Kept apart: the lists below go by day, not by tag.
  final expecting = [
    entry('30', due: '2027-03-01'),
    entry('4', due: '2027-03-01'),
    entry('5', due: '2026-11-01'),
    entry('6'),
    entry('4/1', noTag: true, born: '2026-12-20'),
    entry('30/1', noTag: true, born: '2026-12-01'),
    entry('5/1', noTag: true, born: '2026-12-20'),
    entry('7', noTag: true),
  ];

  List<String> tags({HerdFilter filter = HerdFilter.all, String query = ''}) =>
      filterHerd(
        herd,
        today: today,
        settings: settings,
        filter: filter,
        query: query,
      ).map((e) => e.tag).toList();

  test('the list is sorted by tag', () {
    expect(tags(), ['9', '77', '0412', '1200', 'KZ-12']);
    expect(herd.first.tag, '1200', reason: 'the source list is not touched');
  });

  test('filters', () {
    expect(tags(filter: HerdFilter.cow), ['1200']);
    expect(tags(filter: HerdFilter.bull), ['KZ-12']);
    expect(tags(filter: HerdFilter.heifer), ['0412']);
    expect(tags(filter: HerdFilter.steer), isEmpty);
    expect(tags(filter: HerdFilter.calf), ['77']);
    expect(tags(filter: HerdFilter.sheep), ['9']);
    expect(tags(filter: HerdFilter.needsWeighing), ['9', '77']);
    expect(tags(filter: HerdFilter.approxAge), ['0412']);
  });

  List<String> found(HerdFilter filter, {String query = ''}) => [
    for (final animal in filterHerd(
      expecting,
      today: today,
      settings: settings,
      filter: filter,
      query: query,
    ))
      animal.tag,
  ];

  test('those without a tag go from the oldest', () {
    // The age of the first one is unknown, so its tag can be late already.
    expect(found(HerdFilter.noTag), ['7', '30/1', '4/1', '5/1']);
    expect(found(HerdFilter.noTag, query: '30'), ['30/1']);
  });

  test('those who are expected to give birth go by month', () {
    expect(found(HerdFilter.due), ['5', '4', '30']);
  });

  test('search finds a part of the tag in any case', () {
    expect(tags(query: ' 12 '), ['0412', '1200', 'KZ-12']);
    expect(tags(query: 'kz'), ['KZ-12']);
    expect(tags(query: '5'), isEmpty);
  });

  test('search finds the state number and old tags', () {
    final animals = [
      entry('1', inzh: 'KZL112345678'),
      entry('2', oldTags: ['0999', '0777']),
      entry('3'),
    ];
    List<String> found(String query) => [
      for (final e in filterHerd(
        animals,
        today: today,
        settings: settings,
        query: query,
      ))
        e.tag,
    ];
    expect(found('kzl1'), ['1']);
    expect(found('kzl1 1234 5678'), ['1']);
    expect(found('12345678'), ['1']);
    expect(found('5678'), ['1']);
    expect(found('777'), ['2']);
    expect(found(''), ['1', '2', '3']);
  });

  test('those that left keep their order and are in no other list', () {
    final left = [
      entry('12', left: '2026-12-20', noTag: true, due: '2027-03-01'),
      entry('3', left: '2026-12-01', approx: true, weighed: null),
      entry('120', left: '2025-01-01', inzh: 'KZL112345678'),
    ];
    for (final filter in HerdFilter.values) {
      List<String> found({String query = ''}) => [
        for (final e in filterHerd(
          herd,
          left: left,
          today: today,
          settings: settings,
          filter: filter,
          query: query,
        ))
          e.tag,
      ];
      if (filter == HerdFilter.left) {
        expect(found(), ['12', '3', '120']);
        expect(found(query: '12'), ['12', '120']);
        expect(found(query: '5678'), ['120']);
      } else {
        expect(found(), tags(filter: filter), reason: '$filter');
      }
    }
  });

  test('those that left are in no other number', () {
    HerdCounts count(List<HerdEntry> left) =>
        countHerd(herd, left: left, today: today, settings: settings);
    final without = count([]);
    final counts = count([
      entry('1200', left: '2026-12-20', conflict: true, example: true),
      entry('2', left: '2026-12-20', noTag: true, due: '2026-12-01'),
      entry('3', left: '2026-12-20', approx: true, weighed: null),
    ]);
    expect((without.left, counts.left), (0, 3));
    expect((without.leftExamples, counts.leftExamples), (0, 1));
    for (final filter in HerdFilter.values) {
      expect(
        counts.of(filter),
        filter == HerdFilter.left ? 3 : without.of(filter),
        reason: '$filter',
      );
    }
    expect(counts.total, herd.length);
    expect(counts.byGroup, without.byGroup);
    expect(counts.examples, without.examples);
    expect(counts.conflictingTags, isEmpty);
    expect(counts.expectingThisMonth, 0);
    expect(counts.tagsDue, 0);
  });

  // The state numbers of one farm begin alike and follow one another.
  test('search by a short tag does not find every state number', () {
    final animals = [
      for (var i = 1; i <= 300; i++) entry('$i', inzh: 'KZL1123${10000 + i}'),
    ];
    List<String> found(String query) => [
      for (final e in filterHerd(
        animals,
        today: today,
        settings: settings,
        query: query,
      ))
        e.tag,
    ];
    expect(found('123'), ['123']);
    expect(found('231'), ['231']);
    expect(found('kz'), isEmpty);
    expect(found('0123'), ['123']);
  });

  test('search works together with a filter', () {
    expect(tags(query: '12', filter: HerdFilter.cow), ['1200']);
  });

  test('every group has a filter', () {
    for (final group in AnimalGroup.values) {
      expect(HerdFilter.ofGroup(group).group, group);
    }
  });

  test('the count on a filter is the length of its list', () {
    final counts = countHerd(herd, today: today, settings: settings);
    for (final filter in HerdFilter.values) {
      expect(counts.of(filter), tags(filter: filter).length, reason: '$filter');
    }
    final others = countHerd(expecting, today: today, settings: settings);
    for (final filter in HerdFilter.values) {
      expect(others.of(filter), found(filter).length, reason: '$filter');
    }
    expect(counts.total, 5);
    expect(counts.byGroup[AnimalGroup.steer], 0);
    expect(counts.examples, 1);
  });

  test('conflicting tags are listed once each, in order', () {
    final counts = countHerd(
      [
        entry('100', conflict: true),
        entry('20', conflict: true),
        entry('100', conflict: true),
        entry('5'),
      ],
      today: today,
      settings: settings,
    );
    expect(counts.conflictingTags, ['20', '100']);
  });

  test('numbers about tags', () {
    final counts = countHerd(
      [
        entry('1'),
        entry('1/1', noTag: true, born: '2026-12-20'),
        entry('2/1', noTag: true, born: '2026-12-10'),
        entry('3/1', noTag: true, born: '2026-12-08'),
        entry('4/1', noTag: true, born: '2026-11-01'),
        entry('5/1', noTag: true),
      ],
      today: today,
      settings: settings,
    );
    expect(counts.withoutTag, 5);
    expect(counts.tagsDue, 4);
    expect(counts.tagsLate, 1);
    expect(counts.nextTagDeadline, tagDeadline(day('2026-12-08')));
  });

  test('a tag is late after the last day', () {
    HerdCounts on(CalendarDate today) => countHerd(
      [entry('1/1', noTag: true, born: '2026-12-04')],
      today: today,
      settings: settings,
    );
    final last = tagDeadline(day('2026-12-04'));
    expect((on(last).tagsLate, on(last).nextTagDeadline), (0, last));
    final next = on(last.addDays(1));
    expect((next.tagsLate, next.nextTagDeadline), (1, null));
  });

  test('numbers about calving', () {
    final counts = countHerd(
      [
        entry('1', due: '2026-12-01'),
        entry('2', due: '2026-11-01'),
        entry('3', due: '2027-01-01'),
        entry('4'),
      ],
      today: today,
      settings: settings,
    );
    expect((counts.expecting, counts.expectingThisMonth), (3, 1));
  });
}
