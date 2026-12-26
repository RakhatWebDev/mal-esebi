import 'package:app/domain/hay.dart';
import 'package:app/domain/hay_changes.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// 200 t entered on 1 December, on hay from 1 November to 30 April.
final _winter = HayConfig(
  farmId: 'farm',
  stockT: 200,
  stockDate: day('2026-12-01'),
  winters: {day('2026-11-01'): 180},
);

final _summer = day('2027-08-01');

/// What there is of the stock of 100 cows, they eat a tonne a day.
double _left(HayConfig config, {CalendarDate? on}) => hayPlan(
  config,
  herd: [for (var i = 0; i < 100; i++) entry('$i')],
  left: const [],
  settings: settings,
  today: on ?? today,
).stockT;

void main() {
  test('stock is kept to a kilogram with its day', () {
    final config = _winter.withStock(0.2504, today);
    expect((config.stockT, config.stockDate), (0.25, today));
    expect(_left(config), 0.25);
  });

  test('impossible numbers are refused', () {
    for (final bad in [-1.0, double.nan, double.infinity]) {
      expect(() => _winter.withStock(bad, today), throwsArgumentError);
      expect(
        () => _winter.withNorm(AnimalGroup.cow, bad, today),
        throwsArgumentError,
      );
    }
    for (final bad in [-1, 367]) {
      expect(() => _winter.withDaysOnHay(bad, today), throwsRangeError);
      expect(
        () => _winter.withFeedingFrom(today, today, days: bad),
        throwsRangeError,
      );
    }
    for (final bad in [-1, 101]) {
      expect(() => _winter.withFrostPercent(bad, today), throwsRangeError);
    }
    for (final bad in [0, 2001]) {
      expect(() => _winter.withBaleKg(bad), throwsRangeError);
    }
    expect(_winter.withBaleKg(250).withBaleKg(null), _winter);
  });

  group('a norm', () {
    test('acts from the day it was entered, for its group', () {
      final config = _winter.withNorm(AnimalGroup.cow, 20, today);
      expect(config.norms.of(AnimalGroup.cow, day('2026-12-24')), 10);
      expect(config.norms.of(AnimalGroup.cow, today), 20);
      expect(config.norms.of(AnimalGroup.bull, today), 16);
      expect(_left(config), _left(_winter));
      expect(config.stockT, 200, reason: 'only a person changes the stock');
    });

    test('entered twice on one day is the last one', () {
      final config = _winter
          .withNorm(AnimalGroup.cow, 1, today)
          .withNorm(AnimalGroup.cow, 12.5, today);
      expect(config, _winter.withNorm(AnimalGroup.cow, 12.5, today));
    });

    test('that is the same changes nothing', () {
      final same = _winter.withNorm(AnimalGroup.cow, 10, today);
      expect(same.toJson(), _winter.toJson());
      final config = _winter.withNorm(AnimalGroup.cow, 12, today);
      final later = config.withNorm(AnimalGroup.cow, 12, today.addDays(9));
      expect(later, config);
    });
  });

  group('the addition for frost', () {
    test('acts from the day it was entered until the next one', () {
      final config = _winter
          .withFrostPercent(20, day('2026-12-06'))
          .withFrostPercent(0, day('2026-12-16'));
      expect(config.frostOn(day('2026-12-05')), 0);
      expect(config.frostOn(day('2026-12-15')), 20);
      expect(config.frostOn(today), 0);
      expect(_left(config), 200 - 14 - 10 * 1.2);
    });

    test('that is the same changes nothing', () {
      expect(_winter.withFrostPercent(0, today), _winter);
    });
  });

  // The clock of a phone was ahead and then it was corrected.
  test('a change holds on later days too', () {
    final ahead = today.addDays(3);
    final config = _winter
        .withNorm(AnimalGroup.cow, 20, ahead)
        .withFrostPercent(30, ahead)
        .withNorm(AnimalGroup.cow, 12, today)
        .withFrostPercent(0, today);
    for (final on in [today, ahead, _summer]) {
      expect(config.norms.of(AnimalGroup.cow, on), 12, reason: '$on');
      expect(config.frostOn(on), 0, reason: '$on');
    }
  });

  group('the first day on hay', () {
    test('of the first winter', () {
      final config = const HayConfig(
        farmId: 'farm',
        daysOnHay: 170,
      ).withFeedingFrom(day('2026-11-15'), today);
      expect(config.winters, {day('2026-11-15'): 170});
    });

    test('corrects this winter, so its hay is counted anew', () {
      for (final (first, left) in [
        ('2026-12-20', 195.0),
        ('2026-10-20', 176.0),
        ('2027-01-10', 200.0),
        ('2027-04-29', 200.0),
      ]) {
        final config = _winter.withFeedingFrom(day(first), today);
        expect(_winters(config), {first: 180});
        expect(_left(config), left, reason: first);
      }
      final config = _winter.withFeedingFrom(day('2026-12-05'), _summer);
      expect(_winters(config), {'2026-12-05': 180});
    });

    test('can be erased', () {
      final config = _winter.withFeedingFrom(null, today);
      expect(_winters(config), isEmpty);
      expect(_left(config), 200);
    });

    test('of the next winter leaves the last one', () {
      final next = _winter.withFeedingFrom(day('2027-11-10'), _summer);
      expect(_winters(next), {'2026-11-01': 180, '2027-11-10': 180});
      expect(_left(next, on: _summer), _left(_winter, on: _summer));
      final erased = next.withFeedingFrom(null, _summer);
      expect(_winters(erased), {'2026-11-01': 180});
      expect(_left(erased, on: _summer), 50);
    });

    test('of the next winter can be entered when it has begun', () {
      final on = day('2027-11-20');
      final next = _winter.withFeedingFrom(day('2027-11-10'), on);
      expect(_left(next, on: on), 40);
    });

    test('of the next winter ends this one if it is entered early', () {
      final next = _winter.withFeedingFrom(day('2027-11-10'), today);
      expect(_winters(next), {'2026-11-01': 54, '2027-11-10': 180});
      expect(_left(next), _left(_winter));
      // The year was wrong.
      final corrected = next.withFeedingFrom(day('2026-11-01'), today);
      expect(_winters(corrected), _winters(_winter));
    });

    test('can be entered again for a winter that is still ahead', () {
      final config = _winter
          .withFeedingFrom(day('2027-11-10'), _summer)
          .withFeedingFrom(day('2028-11-10'), _summer);
      expect(_winters(config), {'2026-11-01': 180, '2028-11-10': 180});
    });

    test('does not change the days on hay', () {
      // Another phone has changed them only for the next winter.
      final config = _winter.copyWith(daysOnHay: 90);
      final corrected = config.withFeedingFrom(day('2026-11-15'), today);
      expect(_winters(corrected), {'2026-11-15': 180});
      expect(config.withFeedingFrom(day('2026-11-01'), today), config);
    });

    test('with the days corrects both, also when it is over by then', () {
      final config = _winter.withFeedingFrom(
        day('2026-12-01'),
        today,
        days: 20,
      );
      expect(_winters(config), {'2026-12-01': 20});
      expect(config.daysOnHay, 20);
      expect(_left(config), 180);
    });

    test('of the next winter with its days leaves this one', () {
      final next = _winter.withFeedingFrom(day('2027-11-10'), today, days: 30);
      expect(_winters(next), {'2026-11-01': 54, '2027-11-10': 30});
      expect(_left(next), _left(_winter));
    });

    test('that is erased leaves the days for the next winter', () {
      final config = _winter.withFeedingFrom(null, _summer, days: 90);
      expect(config, _winter.copyWith(daysOnHay: 90));
    });
  });

  group('days on hay', () {
    test('are of this winter and of the ones after it', () {
      final config = _winter.withDaysOnHay(150, today);
      expect(_winters(config), {'2026-11-01': 150});
      expect(config.daysOnHay, 150);
    });

    test('can end this winter', () {
      final config = _winter.withDaysOnHay(40, today);
      expect(_left(config), 190, reason: 'on hay until 11 December');
    });

    test('can make a winter longer when it seems to be over', () {
      final on = day('2027-05-05');
      final config = _winter.withDaysOnHay(200, on);
      expect(_winters(config), {'2026-11-01': 200});
      expect(_left(config, on: on), 45);
    });

    test('in summer are for the next winter', () {
      for (final days in [170, 210]) {
        final config = _winter.withDaysOnHay(days, _summer);
        expect(config, _winter.copyWith(daysOnHay: days));
        final next = config.withFeedingFrom(day('2027-11-10'), _summer);
        expect(_winters(next), {'2026-11-01': 180, '2027-11-10': days});
      }
    });

    test('while no winter is known', () {
      const config = HayConfig(farmId: 'farm');
      expect(config.withDaysOnHay(90, today), config.copyWith(daysOnHay: 90));
    });

    test('of a winter that is ahead', () {
      final next = _winter.withFeedingFrom(day('2027-11-10'), _summer);
      final config = next.withDaysOnHay(90, _summer);
      expect(_winters(config), {'2026-11-01': 180, '2027-11-10': 90});
    });
  });
}

/// Days on hay by the first day, without the removed winters.
Map<String, int> _winters(HayConfig config) => {
  for (final MapEntry(key: first, value: days) in config.winters.entries)
    if (days > 0) '$first': days,
};
