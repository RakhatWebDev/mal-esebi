import '../../data/repositories/animal_repository.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/animal_texts.dart';
import '../common/numbers.dart';
import 'dates.dart';

/// E.g. «Продано 20.12.2026». Null for an animal in the herd.
String? leftOnText(
  AppLocalizations l10n,
  LeftReason? reason,
  CalendarDate? date,
) => reason == null || date == null
    ? null
    : l10n.leftOn(reason.code, formatDate(date));

/// E.g. «Цена: 350 000 ₸». Null when no price was entered.
String? salePriceText(AppLocalizations l10n, int? price) =>
    price == null ? null : l10n.animalSalePrice(formatNumber(price));

/// The second line of an animal that left: why and when, how old it was then,
/// its weight and price.
String leftDetails(
  AppLocalizations l10n,
  HerdEntry animal, {
  required CalendarDate today,
}) => [
  ?leftOnText(l10n, animal.leftReason, animal.leftDate),
  animalDetails(l10n, animal, today: animal.leftDate ?? today),
  ?salePriceText(l10n, animal.salePrice),
].join(' · ');
