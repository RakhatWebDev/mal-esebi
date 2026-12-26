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
  final columns = <String, Object? Function(HerdEntry animal)>{
    'tag': (a) => a.tag,
    'species': (a) => l10n.species(a.species.code),
    'sex': (a) => l10n.sex(a.sex.code),
    // The group that an animal was in when it left does not change any more.
    'group': (a) => l10n.groupSingle(
      groupOf(a, a.leftDate ?? today, settings).code,
    ),
    'born': (a) => a.birthDate,
    'approx': (a) => a.birthApprox ? l10n.exportYes : null,
    'mother': (a) => a.motherTag,
    'sire': (a) => switch ([?a.sireTag, ?a.sireNo]) {
      [] => null,
      final names => names.join(', '),
    },
    'inzh': (a) => a.inzh,
    'kg': (a) => a.lastWeighing?.kg,
    'weighed': (a) => a.lastWeighing?.date,
    'source': (a) => _source(l10n, a.lastWeighing),
    'left': (a) => a.leftDate,
    'reason': (a) => switch (a.leftReason) {
      final reason? => l10n.leftReason(reason.code),
      null => null,
    },
  };
  return [
    [for (final column in columns.keys) l10n.exportColumn(column)],
    for (final animal in [...sortedByTag(herd, (a) => a.tag), ...left])
      [for (final cell in columns.values) cell(animal)],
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
