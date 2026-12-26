import '../data/repositories/animal_repository.dart';
import 'models/models.dart';

/// [animal] with what its card does not have, from the same animal [found] in
/// a list. What a person wrote stays, and what a person erased stays empty.
/// Only an exact date of birth takes the place of an approximate one.
Animal completed(Animal animal, AnimalDraft found) {
  // An empty field has a time only when there was something in it.
  bool isErased(String field, Object? value) =>
      value == null && animal.fieldTs.containsKey(field);
  T? filled<T>(String field, T? value, T? found) =>
      value ?? (isErased(field, value) ? null : found);

  final takesBirth =
      !isErased('birth_date', animal.birthDate) &&
      _takesBirth(animal.birthDate, animal.birthApprox, found);
  return animal.copyWith(
    inzh: filled('inzh', animal.inzh, found.inzh),
    birthDate: takesBirth ? found.birthDate : animal.birthDate,
    birthApprox: takesBirth ? found.birthApprox : animal.birthApprox,
    motherTag: filled('mother_tag', animal.motherTag, found.motherTag),
    sireTag: animal.sireNo == null
        ? filled('sire_tag', animal.sireTag, found.sireTag)
        : animal.sireTag,
    registeredDate: filled(
      'registered_date',
      animal.registeredDate,
      found.registeredDate,
    ),
    purchaseDate: filled(
      'purchase_date',
      animal.purchaseDate,
      found.purchaseDate,
    ),
  );
}

/// Whether [completed] would change the animal of this [card], as far as the
/// card shows it: it does not tell an erased field from one that was never
/// filled in.
bool canComplete(HerdEntry card, AnimalDraft found) =>
    _takesBirth(card.birthDate, card.birthApprox, found) ||
    card.inzh == null && found.inzh != null ||
    card.motherTag == null && found.motherTag != null ||
    card.sireTag == null && card.sireNo == null && found.sireTag != null ||
    card.registeredDate == null && found.registeredDate != null ||
    card.purchaseDate == null && found.purchaseDate != null;

bool _takesBirth(CalendarDate? date, bool isApprox, AnimalDraft found) =>
    found.birthDate != null && (date == null || isApprox && !found.birthApprox);
