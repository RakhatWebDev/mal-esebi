import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/completion.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

typedef CardData = ({
  String? inzh,
  String? born,
  bool approx,
  String? mother,
  String? sire,
  String? registered,
  String? bought,
});

CardData data({
  String? inzh,
  String? born,
  bool approx = false,
  String? mother,
  String? sire,
  String? registered,
  String? bought,
}) => (
  inzh: inzh,
  born: born,
  approx: approx,
  mother: mother,
  sire: sire,
  registered: registered,
  bought: bought,
);

void main() {
  CalendarDate? date(String? iso) => iso == null ? null : day(iso);

  final full = data(
    inzh: 'KZL110000001',
    born: '2020-04-01',
    mother: '7',
    sire: 'Батыр',
    registered: '2020-04-20',
    bought: '2021-05-01',
  );
  final other = data(
    inzh: 'KZL110000002',
    born: '2020-04-02',
    mother: '8',
    sire: 'Арлан',
    registered: '2020-04-21',
    bought: '2021-05-02',
  );
  final about = data(born: '2020-07-02', approx: true);
  final exact = data(born: '2020-04-01');

  // The card, what was found, and the card after it.
  for (final (name, before, found, after) in [
    ('an empty card gets everything', data(), full, full),
    ('what a person wrote stays', full, other, full),
    ('nothing found', full, data(), full),
    (
      'only what is missing',
      data(mother: '7', bought: '2021-05-01'),
      other,
      data(
        inzh: 'KZL110000002',
        born: '2020-04-02',
        mother: '7',
        sire: 'Арлан',
        registered: '2020-04-21',
        bought: '2021-05-01',
      ),
    ),
    ('an exact date instead of an approximate one', about, exact, exact),
    ('an approximate date is better than none', data(), about, about),
    ('but not than an exact one', exact, about, exact),
    (
      'nor than another approximate one',
      about,
      data(born: '2020-07-03', approx: true),
      about,
    ),
    ('the same approximate date stays approximate', about, about, about),
  ]) {
    test(name, () {
      Animal animal(CardData data) => Animal(
        id: 'a',
        farmId: 'f',
        tag: '0412',
        species: Species.cattle,
        sex: Sex.female,
        inzh: data.inzh,
        birthDate: date(data.born),
        birthApprox: data.approx,
        motherTag: data.mother,
        sireTag: data.sire,
        registeredDate: date(data.registered),
        purchaseDate: date(data.bought),
        updatedAt: DateTime.utc(2026),
      );
      final card = HerdEntry(
        id: 'a',
        tag: '0412',
        species: Species.cattle,
        sex: Sex.female,
        inzh: before.inzh,
        birthDate: date(before.born),
        birthApprox: before.approx,
        motherTag: before.mother,
        sireTag: before.sire,
        registeredDate: date(before.registered),
        purchaseDate: date(before.bought),
      );
      final draft = AnimalDraft(
        tag: '0999',
        species: Species.sheep,
        sex: Sex.male,
        inzh: found.inzh,
        birthDate: date(found.born),
        birthApprox: found.approx,
        motherTag: found.mother,
        sireTag: found.sire,
        registeredDate: date(found.registered),
        purchaseDate: date(found.bought),
        notes: 'x',
      );
      expect(completed(animal(before), draft), animal(after));
      expect(canComplete(card, draft), after != before);
    });
  }

  test('what a person has erased stays empty', () {
    final now = DateTime.utc(2026, 12, 26);
    final erased = Animal(
      id: 'a',
      farmId: 'f',
      tag: '0412',
      species: Species.cattle,
      sex: Sex.female,
      fieldTs: {
        for (final field in [
          'inzh', 'birth_date', 'birth_approx', 'mother_tag', 'sire_tag', //
          'registered_date', 'purchase_date',
        ])
          field: now,
      },
      updatedAt: now,
    );
    final found = AnimalDraft(
      tag: '0412',
      species: Species.cattle,
      sex: Sex.female,
      inzh: 'KZL110000001',
      birthDate: day('2020-04-01'),
      motherTag: '7',
      sireTag: 'Батыр',
      registeredDate: day('2020-04-20'),
      purchaseDate: day('2021-05-01'),
    );
    expect(completed(erased, found), erased);
  });

  test('a father that is known by his number in the studbook stays', () {
    final animal = Animal(
      id: 'a',
      farmId: 'f',
      tag: '0412',
      species: Species.cattle,
      sex: Sex.female,
      sireNo: '1234',
      updatedAt: DateTime.utc(2026),
    );
    const card = HerdEntry(
      id: 'a',
      tag: '0412',
      species: Species.cattle,
      sex: Sex.female,
      sireNo: '1234',
    );
    // The table for Excel has the number when there is no name.
    const found = AnimalDraft(
      tag: '0412',
      species: Species.cattle,
      sex: Sex.female,
      sireTag: '1234',
    );
    expect(completed(animal, found), animal);
    expect(canComplete(card, found), isFalse);
  });
}
