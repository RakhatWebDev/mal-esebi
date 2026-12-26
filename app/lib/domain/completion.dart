import '../data/repositories/animal_repository.dart';
import 'models/models.dart';

/// [animal] with what its card does not have, from the same animal [found] in
/// a list. What a person wrote stays. Only an exact date of birth takes the
/// place of an approximate one.
Animal completed(Animal animal, AnimalDraft found) {
  final takesBirth = _takesBirth(animal.birthDate, animal.birthApprox, found);
  return animal.copyWith(
    inzh: animal.inzh ?? found.inzh,
    birthDate: takesBirth ? found.birthDate : animal.birthDate,
    birthApprox: takesBirth ? found.birthApprox : animal.birthApprox,
    motherTag: animal.motherTag ?? found.motherTag,
    sireTag: animal.sireNo == null
        ? animal.sireTag ?? found.sireTag
        : animal.sireTag,
    registeredDate: animal.registeredDate ?? found.registeredDate,
    purchaseDate: animal.purchaseDate ?? found.purchaseDate,
  );
}

/// Whether [completed] would change the animal of this [card].
bool canComplete(HerdEntry card, AnimalDraft found) =>
    _takesBirth(card.birthDate, card.birthApprox, found) ||
    card.inzh == null && found.inzh != null ||
    card.motherTag == null && found.motherTag != null ||
    card.sireTag == null && card.sireNo == null && found.sireTag != null ||
    card.registeredDate == null && found.registeredDate != null ||
    card.purchaseDate == null && found.purchaseDate != null;

bool _takesBirth(CalendarDate? date, bool isApprox, AnimalDraft found) =>
    found.birthDate != null && (date == null || isApprox && !found.birthApprox);
