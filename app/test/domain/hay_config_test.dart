import 'dart:convert';

import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  test('in JSON norms, frost and winters have their days', () {
    final config = HayConfig(
      farmId: 'farm',
      winters: {day('2026-11-01'): 180},
      frost: {day('2026-12-26'): 20, day('2027-01-10'): 0},
      norms: HayNorms(
        sheep: 1.8,
        changes: {
          AnimalGroup.cow: {day('2026-12-26'): 12, day('2027-01-10'): 11.5},
          AnimalGroup.calf: {day('2026-12-26'): 2},
        },
      ),
    );
    final json = jsonDecode(jsonEncode(config)) as Map<String, dynamic>;
    expect(json['winters'], {'2026-11-01': 180});
    expect(json['frost'], {'2026-12-26': 20, '2027-01-10': 0});
    expect(json['norms'], {
      'cow': 10,
      'bull': 16,
      'heifer': 7,
      'steer': 6,
      'calf': 3,
      'sheep': 1.8,
      'cow@2026-12-26': 12,
      'cow@2027-01-10': 11.5,
      'calf@2026-12-26': 2,
    });
    expect(HayConfig.fromJson(json), config);
  });

  test('a norm that is not in JSON is the usual one', () {
    final norms = HayNorms.fromJson({'bull@2026-12-26': 15, 'cow': 11});
    expect(norms.of(AnimalGroup.bull, day('2026-12-25')), 16);
    expect(norms.of(AnimalGroup.bull, today.addDays(1)), 15);
    expect(norms.of(AnimalGroup.cow, today), 11);
  });

  test('a group that only a newer app knows is skipped', () {
    final norms = HayNorms.fromJson({'goat': 2, 'goat@2026-12-26': 3});
    expect(norms, const HayNorms());
  });

  test('a day that does not exist is refused', () {
    expect(
      () => HayNorms.fromJson({'cow@2026-02-30': 12}),
      throwsFormatException,
    );
  });
}
