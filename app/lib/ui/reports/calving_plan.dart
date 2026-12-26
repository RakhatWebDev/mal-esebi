import '../../data/repositories/animal_repository.dart';
import '../../domain/calving.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../animal/dates.dart';

/// The months in which animals of one species are expected to give birth.
typedef CalvingPlan = ({
  Species species,
  Map<CalendarDate, List<HerdEntry>> months,
});

/// Cattle and sheep apart, without a species that nobody is expected from.
List<CalvingPlan> calvingPlans(Iterable<HerdEntry> herd) => [
  for (final species in Species.values)
    if (dueByMonth(herd.where((animal) => animal.species == species))
        case final months when months.isNotEmpty)
      (species: species, months: months),
];

int headsIn(CalvingPlan plan) =>
    plan.months.values.fold(0, (sum, animals) => sum + animals.length);

/// E.g. «КРС» and «Овцы».
String speciesTitle(AppLocalizations l10n, Species species) =>
    switch (species) {
      Species.cattle => l10n.species(species.code),
      Species.sheep => l10n.groupPlural(AnimalGroup.sheep.code),
    };

/// E.g. «№ 0412 · KZL112345678».
String animalNumbers(AppLocalizations l10n, HerdEntry animal) =>
    [l10n.animalTitle(animal.tag), ?animal.inzh].join(' · ');

/// The plan as a message to the vet.
String calvingText(AppLocalizations l10n, List<CalvingPlan> plans) => [
  l10n.duePlan,
  for (final plan in plans) ...[
    '',
    '${speciesTitle(l10n, plan.species)}: ${l10n.valueHeads(headsIn(plan))}',
    for (final MapEntry(key: month, value: animals) in plan.months.entries) ...[
      '',
      '${formatMonth(month, l10n.localeName)}: '
          '${l10n.valueHeads(animals.length)}',
      for (final animal in animals) animalNumbers(l10n, animal),
    ],
  ],
].join('\n');

/// The same as rows of a table, the first with the names of the columns.
List<List<String>> calvingTable(
  AppLocalizations l10n,
  List<CalvingPlan> plans,
) => [
  [
    l10n.dueLabel('other'),
    l10n.importColumn('species'),
    l10n.importColumn('tag'),
    l10n.importColumn('inzh'),
  ],
  for (final (:species, :months) in plans)
    for (final MapEntry(key: month, value: animals) in months.entries)
      for (final animal in animals)
        [
          formatMonth(month, l10n.localeName),
          l10n.species(species.code),
          // With «№» it stays a text: Excel makes 412 of 0412.
          l10n.animalTitle(animal.tag),
          animal.inzh ?? '',
        ],
];
