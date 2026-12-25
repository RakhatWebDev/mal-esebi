import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';

/// Friday 25 December 2026, noon at the farm.
final noon = DateTime.utc(2026, 12, 25, 7);

CalendarDate day(String iso) => CalendarDate.fromJson(iso);

extension AddAnimals on FakeFarm {
  /// Adds a cow unless told otherwise and returns its id.
  Future<String> addAnimal(
    String tag, {
    Species species = Species.cattle,
    Sex sex = Sex.female,
    String? born = '2020-01-01',
    bool approx = false,
    bool example = false,
    (String, double)? weighed,
  }) => animals.add(
    AnimalDraft(
      tag: tag,
      species: species,
      sex: sex,
      birthDate: born == null ? null : day(born),
      birthApprox: approx,
      isExample: example,
    ),
    firstWeighing: weighed == null
        ? null
        : WeighingDraft(date: day(weighed.$1), kg: weighed.$2),
  );

  /// Two animals that came from different phones with the same tag.
  void receiveSameTag(String tag) {
    for (final sex in Sex.values) {
      receive(
        Animal(
          id: newId(),
          farmId: newId(),
          tag: tag,
          species: Species.cattle,
          sex: sex,
          birthDate: day('2022-05-05'),
          tagConflict: true,
          updatedAt: noon,
        ),
      );
    }
  }
}

/// A small herd with every group and every task.
Future<FakeFarm> sampleFarm() async {
  final farm = FakeFarm(now: () => noon);
  await farm.addAnimal(
    '0412',
    born: '2021-10-20',
    weighed: ('2026-12-01', 512.5),
  );
  await farm.addAnimal('0413', born: '2021-12-25', approx: true);
  await farm.addAnimal(
    '0508',
    sex: Sex.male,
    born: '2023-03-15',
    weighed: ('2026-10-10', 780),
  );
  await farm.addAnimal(
    '0601',
    born: '2024-12-01',
    weighed: ('2026-12-20', 341),
  );
  await farm.addAnimal(
    '0702',
    sex: Sex.male,
    born: '2025-06-01',
    weighed: ('2026-12-20', 402.4),
  );
  await farm.addAnimal(
    '0733',
    sex: Sex.male,
    born: '2026-03-10',
    weighed: ('2026-12-20', 186),
    example: true,
  );
  await farm.addAnimal('0120', species: Species.sheep, born: null);
  farm.receiveSameTag('0901');
  await farm.hay.setStock(2);
  return farm;
}

/// A cow for [AnimalRepository.addBatch].
AnimalDraft sampleDraft(String tag) => AnimalDraft(
  tag: tag,
  species: Species.cattle,
  sex: Sex.female,
  birthDate: day('2020-01-01'),
);
