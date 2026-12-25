import 'dart:math';

import 'models/models.dart';

/// How long the hay lasts. All amounts are in tonnes.
class HayPlan {
  const HayPlan({
    required this.dailyByGroupT,
    required this.dailyT,
    required this.needT,
    required this.lastsDays,
    required this.shortT,
    required this.leftT,
    required this.hasStock,
  });

  /// Has every group, also those without animals.
  final Map<AnimalGroup, double> dailyByGroupT;
  final double dailyT;

  /// For all days on hay.
  final double needT;

  /// Full days the stock is enough for. Null when nothing is eaten.
  final int? lastsDays;

  /// What is missing to [needT], 0 when the stock is enough.
  final double shortT;

  /// What stays after all days on hay, 0 when the stock is not enough.
  final double leftT;

  /// False until the farmer enters the stock.
  final bool hasStock;
}

HayPlan hayCalc(Map<AnimalGroup, int> heads, HayConfig config) {
  // Grams are whole numbers, so sums are exact. With fractions of a tonne a
  // stock that is exactly enough could come out a day or a tonne short.
  int grams(AnimalGroup group) =>
      (heads[group] ?? 0) * (config.norms.of(group) * 1000).round();
  final daily = AnimalGroup.values.fold(0, (sum, g) => sum + grams(g));
  final need = daily * config.daysOnHay;
  final stock = (config.stockT * _gramsInTonne).round();

  return HayPlan(
    dailyByGroupT: {
      for (final g in AnimalGroup.values) g: grams(g) / _gramsInTonne,
    },
    dailyT: daily / _gramsInTonne,
    needT: need / _gramsInTonne,
    lastsDays: daily == 0 ? null : stock ~/ daily,
    shortT: max(0, need - stock) / _gramsInTonne,
    leftT: max(0, stock - need) / _gramsInTonne,
    hasStock: stock > 0,
  );
}

const _gramsInTonne = 1000000;
