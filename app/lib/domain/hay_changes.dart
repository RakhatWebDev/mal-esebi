import 'dart:math';

import 'hay.dart';
import 'models/models.dart';

/// What a person changes on some day, see `docs/02-TZ.md` §2.3.
///
/// Only [withStock] changes the stock. Everything else is kept with its days,
/// so what was eaten before stays as it was counted.
extension HayChanges on HayConfig {
  /// Tonnes that there are [today], 0 or more.
  HayConfig withStock(double tonnes, CalendarDate today) => copyWith(
    // The server keeps kilograms.
    stockT: (_notNegative(tonnes) * 1000).round() / 1000,
    stockDate: today,
  );

  /// Weight of one bale, from 1 to 2000 kg.
  HayConfig withBaleKg(int? kg) => copyWith(
    baleKg: kg == null ? null : RangeError.checkValueInInterval(kg, 1, 2000),
  );

  /// Kilograms per head per day, 0 or more.
  HayConfig withNorm(AnimalGroup group, double kg, CalendarDate today) =>
      copyWith(
        norms: norms.copyWith(
          changes: {
            ...norms.changes,
            group: _changed(
              norms.changes[group] ?? const {},
              from: norms.of(group, today),
              to: _notNegative(kg),
              on: today,
            ),
          },
        ),
      );

  /// From 0 to 100.
  HayConfig withFrostPercent(int percent, CalendarDate today) => copyWith(
    frost: _changed(
      frost,
      from: frostOn(today),
      to: RangeError.checkValueInInterval(percent, 0, 100),
      on: today,
    ),
  );

  /// From 0 to 366, for this winter and the next ones. A winter that is over
  /// keeps its days. Only when it would not be over with [days] it is made
  /// longer: cattle can be on hay longer than was expected.
  HayConfig withDaysOnHay(int days, CalendarDate today) {
    RangeError.checkValueInInterval(days, 0, 366);
    final all = wintersOf(this);
    final last = presentWinter(all, today) ?? all.lastOrNull;
    final isOver =
        last == null ||
        (last.end <= today && last.first.addDays(days) <= today);
    return copyWith(
      daysOnHay: days,
      winters: {...winters, if (!isOver) last.first: days},
    );
  }

  /// Null when the winter is not known.
  ///
  /// A day before the end of a winter corrects it, and what was eaten is
  /// counted anew. A later day begins the next winter, and this one ends
  /// [today].
  ///
  /// [days] is the length of the winter that begins on [day], from 0 to 366,
  /// also when it is over by now. Without it this winter keeps its days, and
  /// the next one gets [HayConfig.daysOnHay].
  HayConfig withFeedingFrom(
    CalendarDate? day,
    CalendarDate today, {
    int? days,
  }) {
    if (days != null) RangeError.checkValueInInterval(days, 0, 366);
    final all = wintersOf(this);
    return copyWith(
      daysOnHay: days ?? daysOnHay,
      winters: {
        ...winters,
        for (final winter in all)
          if (winter.end > (day ?? today))
            winter.first: 0
          else if (winter.end > today)
            winter.first: max(0, today.daysSince(winter.first)),
        ?day: days ?? presentWinter(all, today)?.days ?? daysOnHay,
      },
    );
  }
}

double _notNegative(double value) =>
    value >= 0 && value.isFinite ? value : throw ArgumentError.value(value);

/// [byDay] with the value [to] instead of [from] since the day [on].
///
/// Later days are there if the clock of some phone was ahead. They would undo
/// the change one day, so they get the new value too.
Map<CalendarDate, T> _changed<T>(
  Map<CalendarDate, T> byDay, {
  required T from,
  required T to,
  required CalendarDate on,
}) => {
  ...byDay,
  for (final day in byDay.keys)
    if (day > on) day: to,
  if (to != from) on: to,
};
