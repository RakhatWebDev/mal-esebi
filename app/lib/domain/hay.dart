import 'dart:math';

import '../data/repositories/animal_repository.dart';
import 'age.dart';
import 'groups.dart';
import 'models/models.dart';
import 'movement.dart';

/// Where a day is in the season on hay.
enum HaySeason {
  /// The first day on hay is not known, so the stock does not go down.
  notSet,
  ahead,
  now,
  over,
}

/// How long the hay lasts. All amounts are in tonnes.
class HayPlan {
  const HayPlan({
    required this.season,
    required this.feedingFrom,
    required this.daysOnHay,
    required this.normsKg,
    required this.frostPercent,
    required this.hasStock,
    required this.stockT,
    required this.stockBales,
    required this.dailyByGroupT,
    required this.dailyT,
    required this.lastsDays,
    required this.lastsUntil,
    required this.daysLeft,
    required this.needT,
    required this.shortT,
    required this.leftT,
  });

  final HaySeason season;

  /// First day on hay of this winter or the next one, if it is known.
  final CalendarDate? feedingFrom;

  /// Length of that winter.
  final int daysOnHay;

  /// Per head per day, as they are today and without the addition for frost.
  final Map<AnimalGroup, double> normsKg;

  /// The addition for frost today.
  final int frostPercent;

  /// False until the farmer enters the stock. Stays true when it runs out.
  final bool hasStock;

  /// What there is today: the entered stock without what was eaten since then.
  final double stockT;

  /// [stockT] in bales, not rounded. Null while the weight of a bale is unknown.
  final double? stockBales;

  /// Has every group, also those without animals.
  final Map<AnimalGroup, double> dailyByGroupT;
  final double dailyT;

  /// Full days the stock is enough for. Null when nothing is eaten.
  final int? lastsDays;

  /// The day on which there is no longer enough, at most a century ahead. Null
  /// when nothing is eaten.
  final CalendarDate? lastsUntil;

  /// Days on hay that are still ahead, with today.
  final int daysLeft;

  /// For [daysLeft].
  final double needT;

  /// What is missing to [needT], 0 when the stock is enough.
  final double shortT;

  /// What stays after [daysLeft], 0 when the stock is not enough.
  final double leftT;
}

/// The plan for [today], see `docs/02-TZ.md` §2.3.
///
/// [left] are the animals that left the [herd] after the stock was entered, or
/// all that ever left: until then they ate too.
HayPlan hayPlan(
  HayConfig config, {
  required Iterable<HerdEntry> herd,
  required Iterable<HerdEntry> left,
  required FarmSettings settings,
  required CalendarDate today,
}) {
  final heads = <AnimalGroup, int>{};
  for (final animal in herd) {
    heads.update(
      groupOf(animal, today, settings),
      (count) => count + 1,
      ifAbsent: () => 1,
    );
  }
  final winters = wintersOf(config);
  final winter = presentWinter(winters, today);
  final (season, start, daysLeft) = switch (winter) {
    final winter? when winter.first > today => (
      HaySeason.ahead,
      winter.first,
      winter.days,
    ),
    final winter? => (HaySeason.now, today, winter.end.daysSince(today)),
    null when winters.isEmpty => (HaySeason.notSet, today, config.daysOnHay),
    null => (HaySeason.over, today, 0),
  };
  return _plan(
    config,
    heads,
    today: today,
    eaten: _eaten(config, [...herd, ...left], settings, today),
    season: season,
    winter: winter,
    start: start,
    daysLeft: daysLeft,
  );
}

/// [hayPlan] without days: as if the stock was entered [today] and all days on
/// hay were ahead. For screens that do not know the first day on hay yet.
HayPlan hayCalc(
  Map<AnimalGroup, int> heads,
  HayConfig config, {
  required CalendarDate today,
}) => _plan(
  config,
  heads,
  today: today,
  eaten: 0,
  season: HaySeason.notSet,
  winter: null,
  start: null,
  daysLeft: config.daysOnHay,
);

/// A winter on hay. [end] is the first day after it.
typedef HayWinter = ({CalendarDate first, CalendarDate end, int days});

/// The winters that [config] has, in order.
List<HayWinter> wintersOf(HayConfig config) => [
  for (final first in config.winters.keys.toList()..sort())
    if (config.winters[first]! case final days when days > 0)
      (first: first, end: first.addDays(days), days: days),
];

/// The one of [winters] that is on [today] or ahead. Null when all are over.
HayWinter? presentWinter(List<HayWinter> winters, CalendarDate today) =>
    winters.where((winter) => winter.end > today).firstOrNull;

// Amounts are counted in hundredths of a gram. These are whole numbers also
// with an addition of some percent, so sums are exact. With fractions of a
// tonne a stock that is exactly enough could come out a day or a tonne short.
const _inTonne = 100 * 1000 * 1000;

int _norm(HayConfig config, AnimalGroup group, CalendarDate day) =>
    (config.norms.of(group, day) * 1000).round() * (100 + config.frostOn(day));

/// What [animals] ate of the stock before [today].
///
/// Every animal is counted for its own days and by the group it was in then:
/// today's herd was not there all the time.
int _eaten(
  HayConfig config,
  Iterable<HerdEntry> animals,
  FarmSettings settings,
  CalendarDate today,
) {
  final from = config.stockDate;
  if (from == null || from >= today) return 0;
  final perHead = _eatenPerHead(config, from, today);
  var eaten = 0;
  for (final animal in animals) {
    // Only this phone has it, but the stock is for all of them.
    if (animal.isExample) continue;
    final came = arrivalDate(animal);
    final gone = animal.leftDate;
    var day = came != null && came > from ? came : from;
    final until = gone != null && gone < today ? gone : today;
    while (day < until) {
      final next = _nextMonthOfAge(animal, day);
      final change = next != null && next < until ? next : until;
      final sums = perHead[groupOf(animal, day, settings)]!;
      eaten += sums[change.daysSince(from)] - sums[day.daysSince(from)];
      day = change;
    }
  }
  return eaten;
}

/// What a head of each group eats in the first n days from [from], by n. The
/// last n is the day before [until].
Map<AnimalGroup, List<int>> _eatenPerHead(
  HayConfig config,
  CalendarDate from,
  CalendarDate until,
) {
  final winters = wintersOf(config);
  final byGroup = {
    for (final group in AnimalGroup.values) group: [0],
  };
  for (var day = from; day < until; day = day.addDays(1)) {
    final onHay = winters.any((w) => w.first <= day && day < w.end);
    byGroup.forEach((group, sums) {
      sums.add(sums.last + (onHay ? _norm(config, group, day) : 0));
    });
  }
  return byGroup;
}

/// The first day after [day] on which the group of [animal] can be another.
CalendarDate? _nextMonthOfAge(HerdEntry animal, CalendarDate day) =>
    switch (animal.birthDate) {
      final birth? => dayOfAge(birth, ageMonths(birth, day) + 1),
      null => null,
    };

HayPlan _plan(
  HayConfig config,
  Map<AnimalGroup, int> heads, {
  required CalendarDate today,
  required int eaten,
  required HaySeason season,
  required HayWinter? winter,
  required CalendarDate? start,
  required int daysLeft,
}) {
  final byGroup = {
    for (final group in AnimalGroup.values)
      group: (heads[group] ?? 0) * _norm(config, group, today),
  };
  final daily = byGroup.values.fold(0, (sum, amount) => sum + amount);
  final entered = (config.stockT * 1000 * 1000).round() * 100;
  final stock = max(0, entered - eaten);
  final need = daily * daysLeft;
  final lastsDays = daily == 0 ? null : stock ~/ daily;
  final baleKg = config.baleKg;

  return HayPlan(
    season: season,
    feedingFrom: winter?.first,
    daysOnHay: winter?.days ?? config.daysOnHay,
    normsKg: {
      for (final group in AnimalGroup.values)
        group: config.norms.of(group, today),
    },
    frostPercent: config.frostOn(today),
    // Without the first day on hay the stock does not run out, so a zero is a
    // number that was erased.
    hasStock:
        entered > 0 || (config.stockDate != null && season != HaySeason.notSet),
    stockT: stock / _inTonne,
    stockBales: baleKg == null ? null : stock / (baleKg * (_inTonne ~/ 1000)),
    dailyByGroupT: byGroup.map((g, amount) => MapEntry(g, amount / _inTonne)),
    dailyT: daily / _inTonne,
    lastsDays: lastsDays,
    lastsUntil: lastsDays == null
        ? null
        : start?.addDays(min(lastsDays, _century)),
    daysLeft: daysLeft,
    needT: need / _inTonne,
    shortT: max(0, need - stock) / _inTonne,
    leftT: max(0, stock - need) / _inTonne,
  );
}

const _century = 36525;
