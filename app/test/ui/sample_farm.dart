import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';

/// Friday 25 December 2026, noon at the farm.
final noon = DateTime.utc(2026, 12, 25, 7);

CalendarDate day(String iso) => CalendarDate.fromJson(iso);

extension AddAnimals on FakeFarm {
  /// Adds a cow unless told otherwise and returns its id.
  ///
  /// The id is made of the tag, so that its drawing in golden images is always
  /// the same.
  Future<String> addAnimal(
    String tag, {
    Species species = Species.cattle,
    Sex sex = Sex.female,
    String? born = '2020-01-01',
    bool approx = false,
    bool example = false,
    bool tagConflict = false,
    bool noTag = false,
    String? mother,
    String? sire,
    String? sireNo,
    String? inzh,
    String? due,
    String? bought,
    WeighingDraft? weighed,
  }) async {
    final id = '$tag-${sex.code}';
    receive(
      Animal(
        id: id,
        farmId: 'farm',
        tag: tag,
        species: species,
        sex: sex,
        birthDate: born == null ? null : day(born),
        birthApprox: approx,
        isExample: example,
        tagConflict: tagConflict,
        tagTemp: noTag,
        motherTag: mother,
        sireTag: sire,
        sireNo: sireNo,
        inzh: inzh,
        dueDate: due == null ? null : day(due),
        purchaseDate: bought == null ? null : day(bought),
        updatedAt: noon,
      ),
    );
    if (weighed != null) await weighings.add(id, weighed);
    return id;
  }

  /// Two animals that came from different phones with the same tag.
  Future<void> addSameTag(String tag) async {
    for (final sex in Sex.values) {
      await addAnimal(tag, sex: sex, tagConflict: true);
    }
  }
}

/// A weight from the scales.
WeighingDraft scale(String date, double kg) =>
    WeighingDraft(date: day(date), kg: kg);

/// A cow for [AnimalRepository.addBatch].
AnimalDraft sampleDraft(String tag) => AnimalDraft(
  tag: tag,
  species: Species.cattle,
  sex: Sex.female,
  birthDate: day('2020-01-01'),
);

/// A small herd with every group and every task.
Future<FakeFarm> sampleFarm() async {
  final farm = FakeFarm(now: () => noon);
  await farm.addAnimal(
    '0412',
    born: '2021-10-20',
    weighed: scale('2026-12-01', 512.5),
  );
  await farm.addAnimal(
    '0413',
    born: '2021-12-25',
    approx: true,
    due: '2026-12-01',
  );
  await farm.addAnimal(
    '0508',
    sex: Sex.male,
    born: '2023-03-15',
    weighed: WeighingDraft(
      date: day('2026-10-10'),
      kg: 780,
      source: WeighingSource.photo,
      kgLow: 705,
      kgHigh: 850,
    ),
  );
  await farm.addAnimal(
    '0601',
    born: '2024-12-01',
    weighed: scale('2026-12-20', 341),
  );
  await farm.addAnimal(
    '0702',
    sex: Sex.male,
    born: '2025-06-01',
    noTag: true,
    weighed: scale('2026-12-20', 402.4),
  );
  await farm.addAnimal(
    '0733',
    sex: Sex.male,
    born: '2026-03-10',
    weighed: scale('2026-12-20', 186),
    example: true,
  );
  await farm.addAnimal('0120', species: Species.sheep, born: null);
  await farm.addSameTag('0901');
  await farm.hay.setStock(2);
  return farm;
}
