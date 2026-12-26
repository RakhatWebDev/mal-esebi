import 'dart:convert';
import 'dart:io';

import 'package:app/domain/age.dart';
import 'package:app/domain/groups.dart';
import 'package:app/domain/hay.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/domain/tags.dart';
import 'package:app/domain/weight.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

typedef _Json = Map<String, dynamic>;

/// Results of the prototype itself, see `prototype/generate.mjs`.
void main() {
  final examples = jsonDecode(
    File('test/domain/prototype/examples.json').readAsStringSync(),
  ) as _Json;
  List<_Json> table(String name) =>
      (examples[name] as List<dynamic>).cast<_Json>();

  for (final row in table('ages')) {
    test('born ${row['birth']}, today is ${row['today']}', () {
      final birth = row['birth'] == null ? null : day(row['birth'] as String);
      final now = day(row['today'] as String);
      if (birth != null) expect(ageMonths(birth, now), row['months']);

      String text(AgeWords words, {required bool approx}) =>
          ageText(birth, approx: approx, today: now, words: words);
      expect(text(ru, approx: false), row['ru']);
      expect(text(ru, approx: true), row['ruApprox']);
      expect(text(kk, approx: false), row['kk']);
      expect(text(kk, approx: true), row['kkApprox']);

      String group(Species species, Sex sex) => groupOf(
        entry('1', species: species, sex: sex, born: row['birth'] as String?),
        now,
        settings,
      ).code;
      expect(group(Species.cattle, Sex.female), row['female']);
      expect(group(Species.cattle, Sex.male), row['male']);
      expect(group(Species.sheep, Sex.female), row['sheep']);
    });
  }

  for (final row in table('handAges')) {
    test('${row['months']} months old on ${row['today']}', () {
      expect(
        birthFromApproxAge(
          months: row['months'] as num,
          today: day(row['today'] as String),
        ),
        day(row['birth'] as String),
      );
    });
  }

  for (final row in table('needsWeighing')) {
    test('last weighed on ${row['last']}', () {
      final last = row['last'] as String?;
      expect(
        needsWeighing(
          last == null ? null : weighing(last, 400),
          day(row['today'] as String),
        ),
        row['needed'],
      );
    });
  }

  test('order of tags', () {
    final tags = (examples['tags'] as List<dynamic>).cast<String>();
    expect(tags.reversed.toList()..sort(compareTags), tags);
  });

  for (final (i, row) in table('hay').indexed) {
    test('hay, example ${i + 1}', () {
      final heads = (row['heads'] as _Json).cast<String, int>();
      final plan = hayPlan(
        HayConfig(
          farmId: 'farm',
          daysOnHay: row['days'] as int,
          stockT: (row['stock'] as num).toDouble(),
          norms: HayNorms.fromJson(row['norms'] as _Json),
        ),
        herd: herdOf({for (final g in AnimalGroup.values) g: heads[g.code]!}),
        left: const [],
        settings: settings,
        today: today,
      );
      final short = (row['short'] as num).toDouble();
      expect(plan.dailyT, closeTo(row['daily'] as num, 1e-9));
      expect(plan.needT, closeTo(row['need'] as num, 1e-9));
      expect(plan.lastsDays, row['lasts']);
      expect(plan.shortT, closeTo(short > 0 ? short : 0, 1e-9));
      expect(plan.leftT, closeTo(short < 0 ? -short : 0, 1e-9));
    });
  }
}
