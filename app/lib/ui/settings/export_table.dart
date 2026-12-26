import '../../data/repositories/animal_repository.dart';
import '../../domain/groups.dart';
import '../../domain/models/models.dart';
import '../../domain/tags.dart';
import '../../l10n/app_localizations.dart';
import '../common/numbers.dart';

/// The herd for Excel: the names of the columns, then the animals by tag, then
/// the ones that [left], the last to leave first.
List<List<Object?>> herdTable(
  AppLocalizations l10n, {
  required List<HerdEntry> herd,
  required List<HerdEntry> left,
  required CalendarDate today,
  required FarmSettings settings,
}) {
  // The same names as in a list to load. The table is not a way to move the herd
  // to another phone, though: it also has the animals that left. The copy is.
  final columns = <String, Object? Function(HerdEntry animal)>{
    l10n.importColumn('tag'): (a) => a.tag,
    l10n.importColumn('species'): (a) => l10n.species(a.species.code),
    l10n.importColumn('sex'): (a) => l10n.sex(a.sex.code),
    // The group that an animal was in when it left does not change any more.
    l10n.exportColumn('group'): (a) =>
        l10n.groupSingle(groupOf(a, a.leftDate ?? today, settings).code),
    l10n.importColumn('birth_date'): (a) => a.birthDate,
    l10n.exportColumn('approx'): (a) => a.birthApprox ? l10n.exportYes : null,
    l10n.importColumn('mother_tag'): (a) => a.motherTag,
    l10n.importColumn('sire_tag'): (a) => switch ([?a.sireTag, ?a.sireNo]) {
      [] => null,
      final names => names.join(', '),
    },
    l10n.importColumn('inzh'): (a) => a.inzh,
    l10n.exportColumn('kg'): (a) => a.lastWeighing?.kg,
    l10n.exportColumn('weighed'): (a) => a.lastWeighing?.date,
    l10n.exportColumn('source'): (a) => _source(l10n, a.lastWeighing),
    l10n.exportColumn('left'): (a) => a.leftDate,
    l10n.exportColumn('reason'): (a) => switch (a.leftReason) {
      final reason? => l10n.leftReason(reason.code),
      null => null,
    },
  };
  return [
    columns.keys.toList(),
    for (final animal in [...sortedByTag(herd, (a) => a.tag), ...left])
      if (!animal.isExample) [for (final cell in columns.values) cell(animal)],
  ];
}

/// A weight by photo is never shown without its range.
String? _source(AppLocalizations l10n, Weighing? weighing) {
  if (weighing == null) return null;
  final source = l10n.weightSource(weighing.source.code);
  return switch (weighing) {
    Weighing(:final kgLow?, :final kgHigh?) =>
      '$source (${l10n.weightRange(formatNumber(kgLow), formatNumber(kgHigh))})',
    _ => source,
  };
}
