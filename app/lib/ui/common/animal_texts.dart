import '../../data/repositories/animal_repository.dart';
import '../../domain/age.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import 'numbers.dart';

/// E.g. «примерно 2 года 6 мес», or «не указан» when [birth] is null.
String animalAge(
  AppLocalizations l10n,
  CalendarDate? birth, {
  required bool approx,
  required CalendarDate today,
}) => ageText(
  birth,
  approx: approx,
  today: today,
  words: AgeWords(
    years: l10n.ageYears,
    months: l10n.ageMonths,
    lessThanMonth: l10n.ageLessThanMonth,
    approx: l10n.ageApprox,
    unknown: l10n.ageUnknown,
  ),
);

/// E.g. «412 кг». A weight that is not from the scales says so: «410 кг
/// (370–450 кг), по фото».
String animalWeight(AppLocalizations l10n, Weighing weighing) {
  final kg = l10n.valueKg(formatNumber(weighing.kg, decimals: 1));
  final source = l10n.weightSource(weighing.source.code);
  return switch (weighing) {
    Weighing(source: WeighingSource.scale) => kg,
    Weighing(:final kgLow?, :final kgHigh?) =>
      '$kg (${l10n.weightRange(formatNumber(kgLow), formatNumber(kgHigh))}), '
          '$source',
    _ => '$kg, $source',
  };
}

/// Age and last weight in one line, for a row of a list: «5 лет 2 мес ·
/// 512,5 кг».
String animalDetails(
  AppLocalizations l10n,
  HerdEntry animal, {
  required CalendarDate today,
}) {
  final age = animalAge(
    l10n,
    animal.birthDate,
    approx: animal.birthApprox,
    today: today,
  );
  return [
    // «не указан» alone would not say what is missing.
    animal.birthDate == null ? '${l10n.ageLabel.toLowerCase()} $age' : age,
    switch (animal.lastWeighing) {
      final weighing? => animalWeight(l10n, weighing),
      null => '${l10n.weightLabel.toLowerCase()} ${l10n.weightNone}',
    },
  ].join(' · ');
}
