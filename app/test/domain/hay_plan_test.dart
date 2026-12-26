import 'dart:io';

import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/groups.dart';
import 'package:app/domain/hay.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// 100 t entered on 1 December, on hay from 1 November to 30 April.
final _winter = HayConfig(
  farmId: 'farm',
  stockT: 100,
  stockDate: day('2026-12-01'),
  winters: {day('2026-11-01'): 180},
);

HayConfig _from(String first) => _winter.copyWith(winters: {day(first): 180});

/// Norms of a cow by the day from which they act.
HayNorms _cowNorms(Map<String, double> byDay) => HayNorms(
  changes: {
    AnimalGroup.cow: {
      for (final MapEntry(key: since, value: kg) in byDay.entries)
        day(since): kg,
    },
  },
);

/// 100 cows eat a tonne a day.
final _cows = [for (var i = 0; i < 100; i++) entry('$i')];

HayPlan _plan(
  HayConfig config, {
  List<HerdEntry>? herd,
  List<HerdEntry> left = const [],
  CalendarDate? on,
}) => hayPlan(
  config,
  herd: herd ?? _cows,
  left: left,
  settings: settings,
  today: on ?? today,
);

void main() {
  test('in the middle of the winter', () {
    final plan = _plan(_winter);
    expect(plan.season, HaySeason.now);
    expect(plan.dailyT, 1);
    expect(plan.stockT, 76, reason: '24 days are eaten, today is not');
    expect((plan.lastsDays, plan.lastsUntil), (76, day('2027-03-11')));
    expect((plan.daysLeft, plan.needT), (126, 126));
    expect((plan.shortT, plan.leftT), (50, 0));
    expect((plan.feedingFrom, plan.daysOnHay), (day('2026-11-01'), 180));
  });

  test('before the winter nothing is eaten', () {
    final plan = _plan(_from('2027-01-10'));
    expect(
      (plan.season, plan.feedingFrom),
      (HaySeason.ahead, day('2027-01-10')),
    );
    expect(plan.stockT, 100);
    expect((plan.lastsDays, plan.lastsUntil), (100, day('2027-04-20')));
    expect((plan.daysLeft, plan.needT, plan.shortT), (180, 180, 80));
  });

  test('on the first day on hay all of it is there', () {
    final plan = _plan(_from('2026-12-25'));
    expect((plan.season, plan.stockT), (HaySeason.now, 100));
    expect((plan.daysLeft, plan.lastsUntil), (180, day('2027-04-04')));
  });

  test('stock entered before the winter waits for it', () {
    final config = _from('2026-12-20').copyWith(stockDate: day('2026-09-01'));
    expect(_plan(config).stockT, 95);
  });

  test('after the winter nothing more is eaten', () {
    final config = _winter.copyWith(stockT: 200);
    final last = _plan(config, on: day('2027-04-29'));
    expect((last.season, last.daysLeft, last.stockT), (HaySeason.now, 1, 51));
    for (final after in ['2027-04-30', '2027-08-01']) {
      final plan = _plan(config, on: day(after));
      expect((plan.season, plan.daysLeft), (HaySeason.over, 0), reason: after);
      expect((plan.stockT, plan.needT, plan.shortT), (50, 0, 0), reason: after);
      expect(plan.feedingFrom, isNull, reason: 'the next one is not known');
    }
  });

  test('until the first day on hay is known the stock stays', () {
    final config = _winter.copyWith(winters: {}, daysOnHay: 170);
    final plan = _plan(config);
    expect((plan.season, plan.feedingFrom), (HaySeason.notSet, null));
    expect((plan.stockT, plan.daysLeft, plan.needT), (100, 170, 170));
    expect((plan.lastsUntil, plan.daysOnHay), (day('2027-04-04'), 170));
    final old = hayCalc({AnimalGroup.cow: 100}, config, today: today);
    expect(
      (plan.dailyT, plan.lastsDays, plan.shortT),
      (old.dailyT, old.lastsDays, old.shortT),
    );
  });

  test('stock without its day stays', () {
    expect(_plan(_winter.copyWith(stockDate: null)).stockT, 100);
  });

  test('stock can run out', () {
    final plan = _plan(_winter.copyWith(stockT: 20));
    expect((plan.hasStock, plan.stockT), (true, 0));
    expect((plan.lastsDays, plan.lastsUntil), (0, today));
    expect(plan.shortT, 126);
    final none = _plan(_winter.copyWith(stockT: 0));
    expect(none.hasStock, isTrue, reason: 'nothing is left');
  });

  test('when nothing is eaten the hay does not end', () {
    final plan = _plan(_winter, herd: []);
    expect((plan.dailyT, plan.lastsDays, plan.lastsUntil), (0, null, null));
  });

  test('a day that is too far for a calendar is not a mistake', () {
    final plan = _plan(
      _winter.copyWith(
        stockT: 99999,
        norms: const HayNorms(cow: 0.001),
        stockDate: today,
      ),
      herd: [entry('1')],
    );
    expect(plan.lastsDays, 99999000000);
    expect(plan.lastsUntil!.year, 2126);
  });

  test('stock in bales', () {
    expect(_plan(_winter).stockBales, isNull);
    expect(_plan(_winter.copyWith(baleKg: 400)).stockBales, 190);
    expect(_plan(_winter.copyWith(baleKg: 1600)).stockBales, 47.5);
  });

  test('the addition for frost is in every number', () {
    final config = _winter.copyWith(frost: {day('2026-11-20'): 25});
    final plan = _plan(config);
    expect((plan.dailyT, plan.dailyByGroupT[AnimalGroup.cow]), (1.25, 1.25));
    expect(plan.stockT, 70);
    expect((plan.lastsDays, plan.needT), (56, 157.5));
    expect((plan.frostPercent, plan.normsKg[AnimalGroup.cow]), (25, 10));
  });

  group('what was eaten before stays as it was counted', () {
    test('when a norm changes', () {
      final norms = _cowNorms({'2026-12-16': 20, '2026-12-21': 5});
      final plan = _plan(_winter.copyWith(norms: norms));
      expect(plan.stockT, 100 - 15 - 5 * 2 - 4 * 0.5);
      expect((plan.dailyT, plan.normsKg[AnimalGroup.cow]), (0.5, 5));
      expect(plan.normsKg[AnimalGroup.bull], 16);
    });

    test('when the frost begins and ends', () {
      final frost = {day('2026-12-06'): 20, day('2026-12-16'): 0};
      final plan = _plan(_winter.copyWith(frost: frost));
      expect(plan.stockT, 100 - 14 - 10 * 1.2);
      expect((plan.dailyT, plan.frostPercent), (1, 0));
    });

    test('when a change was made before the stock was entered', () {
      final config = _winter.copyWith(
        norms: _cowNorms({'2026-10-01': 30, '2026-11-20': 20}),
        frost: {day('2026-11-25'): 50},
      );
      expect(_plan(config).stockT, 100 - 24 * 3);
    });

    test('and a day that has not come yet changes nothing', () {
      final config = _winter.copyWith(
        norms: _cowNorms({'2026-12-26': 20}),
        frost: {day('2026-12-26'): 50},
      );
      final plan = _plan(config);
      expect((plan.stockT, plan.dailyT), (76, 1));
      expect(_plan(config, on: day('2026-12-27')).stockT, 75 - 3);
    });
  });

  group('several winters', () {
    final both = _winter.copyWith(
      stockT: 200,
      winters: {day('2027-11-10'): 100, day('2026-11-01'): 180},
    );

    test('the hay of the last one stays eaten when the next is known', () {
      final plan = _plan(both, on: day('2027-08-01'));
      expect((plan.season, plan.stockT), (HaySeason.ahead, 50));
      expect((plan.feedingFrom, plan.daysOnHay), (day('2027-11-10'), 100));
      expect((plan.daysLeft, plan.needT), (100, 100));
      expect(plan.lastsUntil, day('2027-12-30'));
    });

    test('both are eaten', () {
      final plan = _plan(both, on: day('2027-11-20'));
      expect((plan.season, plan.stockT), (HaySeason.now, 40));
      expect(plan.daysLeft, 90);
    });

    test('until this one ends the next one is not shown', () {
      final plan = _plan(both);
      expect((plan.season, plan.daysLeft), (HaySeason.now, 126));
      expect((plan.feedingFrom, plan.daysOnHay), (day('2026-11-01'), 180));
    });

    // Two phones without a network have entered the same one.
    test('that overlap are eaten once', () {
      final config = _winter.copyWith(
        winters: {day('2026-11-05'): 180, day('2026-11-01'): 180},
      );
      final plan = _plan(config);
      expect((plan.stockT, plan.feedingFrom), (76, day('2026-11-01')));
    });

    test('a removed one is not there', () {
      final config = _winter.copyWith(
        winters: {day('2026-11-01'): 0, day('2026-12-20'): 180},
      );
      final plan = _plan(config);
      expect((plan.stockT, plan.feedingFrom), (95, day('2026-12-20')));
      final none = _winter.copyWith(winters: {day('2026-11-01'): 0});
      expect(_plan(none).season, HaySeason.notSet);
    });
  });

  group('an animal eats only while it is in the herd', () {
    test('300 calves born yesterday change one day', () {
      final calves = [
        for (var i = 0; i < 300; i++) entry('c$i', born: '2026-12-24'),
      ];
      final before = _plan(_winter).stockT;
      final after = _plan(_winter, herd: [..._cows, ...calves]);
      expect(before - after.stockT, closeTo(0.9, 1e-9));
      expect(after.dailyT, 1.9);
    });

    test('a bought one from the day it was bought', () {
      final bought = entry('b', born: '2020-01-01', bought: '2026-12-15');
      final plan = _plan(_winter, herd: [..._cows, bought]);
      expect(plan.stockT, closeTo(76 - 0.1, 1e-9));
    });

    test('one sold in the middle of the winter until that day', () {
      final sold = entry('s', left: '2026-12-11');
      final plan = _plan(_winter, left: [sold]);
      expect(plan.stockT, closeTo(76 - 0.1, 1e-9));
      expect(plan.dailyT, 1, reason: 'it does not eat today');
    });

    test('one that left before the stock was entered eats nothing', () {
      final plan = _plan(
        _winter,
        left: [
          entry('1', left: '2026-11-20'),
          entry('2', left: '2026-12-01'),
          entry('3', born: '2026-12-10', left: '2026-12-05'),
        ],
      );
      expect(plan.stockT, 76);
    });
  });

  test('an example eats nothing of the real hay', () {
    final herd = [..._cows, entry('9001', example: true)];
    expect(_plan(_winter, herd: herd).stockT, 76);
  });

  group('the same as day by day', () {
    double eaten(HayConfig config, List<HerdEntry> animals, CalendarDate on) {
      var tonnes = 0.0;
      for (var d = config.stockDate!; d < on; d = d.addDays(1)) {
        final onHay = config.winters.entries.any(
          (winter) => winter.key <= d && d < winter.key.addDays(winter.value),
        );
        if (!onHay) continue;
        for (final e in animals) {
          final came = e.purchaseDate ?? e.birthDate;
          if (came != null && came > d) continue;
          if (e.leftDate case final left? when left <= d) continue;
          final kg = config.norms.of(groupOf(e, d, settings), d);
          tonnes += kg * (100 + config.frostOn(d)) / 100000;
        }
      }
      return tonnes;
    }

    // Everyone moves to the next group on another day, some on days that not
    // every month has.
    final births = [
      for (final year in [2024, 2025, 2026])
        for (var month = 1; month <= 12; month++)
          for (final d in [1, 15, 28, 29, 30, 31])
            if (DateTime.utc(year, month, d).month == month)
              CalendarDate(year, month, d).toJson(),
    ];
    final herd = [
      for (final (i, born) in births.indexed)
        entry(
          '$i',
          sex: i.isEven ? Sex.female : Sex.male,
          species: i % 7 == 0 ? Species.sheep : Species.cattle,
          born: born,
          bought: i % 5 == 0 ? '2027-01-31' : null,
        ),
    ];
    final left = [
      for (final (i, born) in births.indexed)
        if (i % 3 == 0)
          entry('l$i', born: born, left: '2027-02-${10 + i % 18}'),
    ];
    final config = _winter.copyWith(
      stockT: 1000,
      stockDate: day('2026-10-15'),
      winters: {day('2026-11-01'): 120, day('2027-05-20'): 180},
      frost: {day('2026-12-31'): 15, day('2027-01-31'): 0},
      norms: _cowNorms({'2026-11-15': 11.5, '2027-02-10': 9}),
    );
    for (final on in ['2026-11-02', '2027-02-28', '2027-03-01', '2027-06-01']) {
      test(on, () {
        final now = day(on);
        // Born later than that is not in the herd yet.
        final present = [
          for (final e in herd)
            if (e.birthDate! <= now) e,
        ];
        final gone = [
          for (final e in left)
            if (e.birthDate! <= e.leftDate!) e,
        ];
        final plan = _plan(config, herd: present, left: gone, on: now);
        final expected = 1000 - eaten(config, [...present, ...gone], now);
        expect(plan.stockT, closeTo(expected, 1e-6));
      });
    }

    test('in a week without changes the stock goes down by seven days', () {
      final before = _plan(_winter);
      final after = _plan(_winter, on: today.addDays(7));
      expect(before.stockT - after.stockT, closeTo(7 * before.dailyT, 1e-9));
    });
  });

  test('a whole winter of 1000 animals takes less than 50 ms', () {
    final herd = [
      for (var i = 0; i < 1000; i++)
        entry('$i', born: day('2026-10-01').addDays(-i * 2).toJson()),
    ];
    var best = const Duration(days: 1);
    for (var i = 0; i < 10; i++) {
      final watch = Stopwatch()..start();
      _plan(
        _winter.copyWith(
          stockDate: day('2026-11-01'),
          frost: {
            for (var i = 0; i < 180; i += 5)
              day('2026-11-01').addDays(i): i % 30,
          },
        ),
        herd: herd,
        on: day('2027-04-30'),
      );
      if (watch.elapsed < best) best = watch.elapsed;
    }
    stdout.writeln('hayPlan: ${best.inMicroseconds} µs');
    expect(best, lessThan(const Duration(milliseconds: 50)));
  });
}
