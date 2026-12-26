import '../../data/repositories/animal_repository.dart';
import '../../domain/models/models.dart';
import '../../domain/movement.dart';
import '../../l10n/app_localizations.dart';
import '../animal/dates.dart';
import '../animal/leave_texts.dart';
import '../animal/weight_texts.dart';
import '../common/animal_texts.dart';
import 'calving_plan.dart';

/// How the animals of one species came and left in a month.
typedef SpeciesMovement = ({Species species, HerdMovement movement});

/// Cattle and sheep apart, without a species that the farm did not have in this
/// [month]. [left] are all animals that left the [herd] at any time.
List<SpeciesMovement> speciesMovements(
  CalendarDate month, {
  required Iterable<HerdEntry> herd,
  required Iterable<HerdEntry> left,
}) => [
  for (final species in Species.values)
    if (movement(
          month,
          herd: herd.where((animal) => animal.species == species),
          left: left.where((animal) => animal.species == species),
        )
        case final result
        when result.start > 0 || result.end > 0 || hasChanged(result))
      (species: species, movement: result),
];

/// Animals that came or left in the same way. [code] chooses the name in
/// `movementRow`, [dayOf] tells when it happened.
typedef MovementChange = ({
  String code,
  List<HerdEntry> animals,
  CalendarDate? Function(HerdEntry animal) dayOf,
});

/// Every way to come and to leave, also those without animals.
List<MovementChange> changesOf(HerdMovement movement) => [
  (code: 'born', animals: movement.born, dayOf: (animal) => animal.birthDate),
  (
    code: 'bought',
    animals: movement.bought,
    dayOf: (animal) => animal.purchaseDate,
  ),
  for (final MapEntry(key: reason, value: animals) in movement.left.entries)
    (code: reason.code, animals: animals, dayOf: (animal) => animal.leftDate),
];

bool hasChanged(HerdMovement movement) =>
    changesOf(movement).any((change) => change.animals.isNotEmpty);

/// E.g. «№ 0508 · KZL112345678 · 20.12.2026 · 412 кг · Цена: 350 000 ₸», or
/// «№ 0508/1 · примерно 20.12.2026» when the age was entered by hand.
String changeText(
  AppLocalizations l10n,
  HerdEntry animal,
  MovementChange change,
) => [
  animalNumbers(l10n, animal),
  if (change.dayOf(animal) case final day?)
    change.code == 'born' && animal.birthApprox
        ? l10n.ageApprox(formatDate(day))
        : formatDate(day),
  if (change.code == LeftReason.sold.code ||
      change.code == LeftReason.slaughtered.code) ...[
    if (animal.lastWeighing case final weighing?)
      [
        animalWeight(l10n, weighing),
        // An older weight is not the weight of the sale.
        if (weighing.date != animal.leftDate) formatDate(weighing.date),
      ].join(', '),
    ?salePriceText(l10n, animal.salePrice),
  ],
].join(' · ');

/// The report as a message.
String movementText(
  AppLocalizations l10n,
  CalendarDate month,
  List<SpeciesMovement> movements,
) {
  String line(String code, int count) =>
      '${l10n.movementRow(code)}: ${l10n.valueHeads(count)}';
  return [
    '${l10n.movementTitle}: ${formatMonth(month, l10n.localeName)}',
    for (final (:species, :movement) in movements) ...[
      '',
      speciesTitle(l10n, species),
      line('start', movement.start),
      for (final change in changesOf(movement))
        if (change.animals.isNotEmpty) ...[
          line(change.code, change.animals.length),
          for (final animal in change.animals) changeText(l10n, animal, change),
        ],
      line('end', movement.end),
    ],
  ].join('\n');
}

/// Everyone who came or left as rows of a table, the first with the names of
/// the columns.
List<List<Object?>> movementTable(
  AppLocalizations l10n,
  CalendarDate month,
  List<SpeciesMovement> movements,
) => [
  [
    formatMonth(month, l10n.localeName),
    l10n.fieldDate,
    l10n.importColumn('species'),
    l10n.importColumn('sex'),
    l10n.importColumn('tag'),
    l10n.importColumn('inzh'),
    l10n.importColumn('birth_date'),
    l10n.exportColumn('approx'),
    l10n.exportColumn('kg'),
    l10n.exportColumn('weighed'),
    l10n.exportColumn('source'),
    l10n.exportColumn('price'),
  ],
  for (final (species: _, :movement) in movements)
    for (final change in changesOf(movement))
      for (final animal in change.animals)
        [
          l10n.movementRow(change.code),
          change.dayOf(animal),
          l10n.species(animal.species.code),
          l10n.sex(animal.sex.code),
          animal.tag,
          animal.inzh,
          animal.birthDate,
          if (animal.birthApprox) l10n.exportYes else null,
          animal.lastWeighing?.kg,
          animal.lastWeighing?.date,
          if (animal.lastWeighing case final weighing?)
            [
              l10n.weightSource(weighing.source.code),
              ?weightRange(l10n, weighing),
            ].join(', ')
          else
            null,
          animal.salePrice,
        ],
];
