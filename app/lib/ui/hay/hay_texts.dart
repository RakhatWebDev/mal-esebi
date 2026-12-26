import 'package:intl/intl.dart';

import '../../domain/hay.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/numbers.dart';

/// An amount of hay without its unit. What a calf eats in a day is 0,003 t,
/// and [formatTonnes] alone would round it to nothing.
String formatHay(double tonnes) =>
    tonnes < 0.01 ? formatNumber(tonnes, decimals: 4) : formatTonnes(tonnes);

/// «10 мая», not torn at the end of a line. A day that is almost a year or more
/// from [today] has its year: «10 ноября» would be taken for the last one.
String formatHayDay(
  CalendarDate day,
  AppLocalizations l10n, {
  required CalendarDate today,
}) {
  final format = day.daysSince(today).abs() < 300
      ? DateFormat.MMMMd(l10n.localeName)
      : DateFormat.yMMMMd(l10n.localeName);
  return format
      .format(DateTime(day.year, day.month, day.day))
      .replaceAll(' ', '\u00a0');
}

/// The texts that «Сено» and the card on «Сегодня» have in common.
extension HayTexts on HayPlan {
  /// How long the hay lasts. Null when nobody eats it.
  String? lastsText(AppLocalizations l10n, {required CalendarDate today}) {
    if (!hasStock) return l10n.todayHayNoStock;
    if (stockT == 0) return l10n.hayRunOut;
    final days = lastsDays;
    if (days == null) return null;
    // The first day on hay is not known, so neither is the last one.
    if (season == HaySeason.notSet) {
      return l10n.todayHayLasts(formatNumber(days));
    }
    return l10n.hayLastsUntil(formatHayDay(lastsUntil!, l10n, today: today));
  }

  /// What there is today, also in bales when their weight is known and there is
  /// about one or more.
  String leftText(AppLocalizations l10n) => switch (stockBales?.round()) {
    null || 0 => l10n.hayLeft(formatHay(stockT)),
    final bales => l10n.hayLeftBales(formatHay(stockT), bales),
  };

  /// Whether it is enough to the end of a winter that is known.
  String seasonText(AppLocalizations l10n) => shortT > 0
      ? l10n.haySeasonShort(formatHay(shortT))
      : l10n.haySeasonSpare(formatHay(leftT));

  /// What there is after the winter.
  String overText(AppLocalizations l10n) =>
      hasStock ? l10n.haySeasonOver(formatHay(stockT)) : l10n.todayHayNoStock;

  /// Null when the winter has begun or is not known.
  String? startsText(AppLocalizations l10n, {required CalendarDate today}) =>
      season == HaySeason.ahead
      ? l10n.haySeasonStarts(formatHayDay(feedingFrom!, l10n, today: today))
      : null;

  /// Null when nothing is added.
  String? frostText(AppLocalizations l10n) =>
      frostPercent > 0 ? l10n.hayFrostOn(formatNumber(frostPercent)) : null;
}
