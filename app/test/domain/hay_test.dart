import 'package:app/domain/hay.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

HayConfig _config({
  double stock = 0,
  int days = 180,
  HayNorms norms = const HayNorms(),
}) => HayConfig(farmId: 'farm', stockT: stock, daysOnHay: days, norms: norms);

void main() {
  test('tonnes a day for every group', () {
    final plan = hayCalc({
      AnimalGroup.cow: 20,
      AnimalGroup.sheep: 30,
    }, _config());
    expect(plan.dailyByGroupT[AnimalGroup.cow], 0.2);
    expect(plan.dailyByGroupT[AnimalGroup.sheep], 0.045);
    expect(plan.dailyByGroupT[AnimalGroup.bull], 0);
  });

  test('stock that is exactly enough is not short', () {
    // 0.1 + 0.2 is a little more than 0.3 in floating point.
    final plan = hayCalc(
      {AnimalGroup.calf: 1, AnimalGroup.sheep: 1},
      _config(
        stock: 0.0003,
        days: 1,
        norms: const HayNorms(calf: 0.1, sheep: 0.2),
      ),
    );
    expect(plan.shortT, 0);
    expect(plan.leftT, 0);
    expect(plan.lastsDays, 1);
  });

  test('an unfinished day is not counted', () {
    final plan = hayCalc({AnimalGroup.cow: 100}, _config(stock: 1.99));
    expect(plan.lastsDays, 1);
  });

  test('knows whether the stock was entered', () {
    expect(hayCalc({}, _config()).hasStock, isFalse);
    expect(hayCalc({}, _config(stock: 1)).hasStock, isTrue);
    // A digit was typed and erased.
    final erased = _config().copyWith(stockDate: day('2026-12-25'));
    expect(hayCalc({}, erased).hasStock, isFalse);
  });
}
