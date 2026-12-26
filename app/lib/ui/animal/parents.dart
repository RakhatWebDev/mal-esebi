import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/repositories/animal_repository.dart';
import '../../domain/find.dart';
import '../../domain/models/models.dart';
import '../common/farm_data.dart';

/// Animals that left the herd, the last to leave first.
final leftHerdProvider = StreamProvider<List<HerdEntry>>(
  (ref) => ref.watch(animalRepositoryProvider).watchLeft(),
);

/// Finds mothers or fathers by the number that is written on a card.
final parentsProvider = Provider.family<Parents, Sex>(
  (ref, sex) => Parents(
    sex,
    herd: ref.watch(herdProvider).value ?? const [],
    left: ref.watch(leftHerdProvider).value ?? const [],
  ),
);

/// A father as he is written on the cards of his calves: a tag or a name, and
/// his number in the breeding register if it was entered.
typedef Sire = ({String name, String? number});

/// The fathers of the youngest [species] born on the farm, each one once.
List<Sire> recentSires(
  Iterable<HerdEntry> herd,
  Species species, {
  int count = 4,
}) {
  final calves =
      [
        for (final animal in herd)
          if (animal.species == species &&
              animal.sireTag != null &&
              animal.birthDate != null &&
              // The father of a bought one is on another farm.
              animal.purchaseDate == null)
            animal,
      ]..sort((a, b) {
        final byBirth = b.birthDate!.compareTo(a.birthDate!);
        return byBirth != 0 ? byBirth : a.sireTag!.compareTo(b.sireTag!);
      });
  final sires = <String, Sire>{};
  for (final calf in calves) {
    final name = calf.sireTag!;
    // His number can be entered for one calf and not for the other.
    sires.update(
      name.toLowerCase(),
      (sire) => (name: sire.name, number: sire.number ?? calf.sireNo),
      ifAbsent: () => (name: name, number: calf.sireNo),
    );
  }
  return sires.values.take(count).toList();
}
