import '../data/repositories/animal_repository.dart';
import 'age.dart';
import 'models/models.dart';

/// The group of an animal in the herd list on the day [today].
AnimalGroup groupOf(
  HerdEntry entry,
  CalendarDate today,
  FarmSettings settings,
) => _group(entry.species, entry.sex, entry.birthDate, today, settings);

/// The same for the animal card.
AnimalGroup groupOfAnimal(
  Animal animal,
  CalendarDate today,
  FarmSettings settings,
) => _group(animal.species, animal.sex, animal.birthDate, today, settings);

/// An animal of unknown age counts as an adult.
AnimalGroup _group(
  Species species,
  Sex sex,
  CalendarDate? birth,
  CalendarDate today,
  FarmSettings settings,
) {
  if (species == Species.sheep) return AnimalGroup.sheep;
  final months = birth == null ? null : ageMonths(birth, today);
  bool youngerThan(int limit) => months != null && months < limit;

  if (youngerThan(settings.calfUntilMonths)) return AnimalGroup.calf;
  return switch (sex) {
    Sex.male =>
      youngerThan(settings.steerUntilMonths)
          ? AnimalGroup.steer
          : AnimalGroup.bull,
    Sex.female =>
      youngerThan(settings.heiferUntilMonths)
          ? AnimalGroup.heifer
          : AnimalGroup.cow,
  };
}
