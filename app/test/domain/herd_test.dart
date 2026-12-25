import 'package:app/domain/herd.dart';
import 'package:app/domain/models/models.dart';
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

  test('search finds a part of the tag in any case', () {
    expect(tags(query: ' 12 '), ['0412', '1200', 'KZ-12']);
    expect(tags(query: 'kz'), ['KZ-12']);
    expect(tags(query: '5'), isEmpty);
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
}
