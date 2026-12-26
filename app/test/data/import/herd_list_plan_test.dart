import 'package:app/data/import/herd_list_columns.dart';
import 'package:app/data/import/herd_list_plan.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../domain/helpers.dart' show day, entry, today;
import 'list_rows.dart';

const _names = [
  'Бирка',
  'ИНЖ',
  'Вид',
  'Пол',
  'Дата рождения',
  'Дата примерная',
  'Мать',
  'Отец',
  'Дата регистрации',
  'Дата покупки',
  'Дата выбытия',
];

/// A row under [_names].
List<Object?> row({
  Object? tag,
  Object? inzh,
  Object? species = 'КРС',
  Object? sex = 'самка',
  Object? born,
  Object? approx,
  Object? mother,
  Object? sire,
  Object? registered,
  Object? bought,
  Object? left,
}) => [
  tag, inzh, species, sex, born, approx, mother, sire, registered, bought, //
  left,
];

const inzh1 = 'KZL112345678';
const inzh2 = 'KZL187654321';

void main() {
  HerdListPlan plan(
    List<List<Object?>> rows, {
    List<String> names = _names,
    List<HerdEntry> herd = const [],
    List<HerdEntry> left = const [],
    Species? species,
  }) => planHerdList(
    findColumns(rowsOf([names, ...rows])),
    herd: herd,
    left: left,
    species: species,
    today: today,
  );

  /// The numbers of rows with their errors. Fails when anything is loaded.
  Map<int, RowError> errors(HerdListPlan plan) => {
    for (final (:row, :error) in plan.errors) row: error,
  };

  /// `new`, `same`, `left` or the error of the only row, or the id of the card
  /// to complete.
  String fate(
    List<Object?> only, {
    List<HerdEntry> herd = const [],
    List<HerdEntry> left = const [],
  }) {
    final p = plan([only], herd: herd, left: left);
    return [
      for (final _ in p.added) 'new',
      ...p.completed.keys,
      for (var i = 0; i < p.same; i++) 'same',
      for (var i = 0; i < p.left; i++) 'left',
      for (final (row: _, :error) in p.errors) error.name,
    ].single;
  }

  test('a new animal gets everything from its row', () {
    final a = plan([
      row(
        tag: '№ 0412',
        inzh: 'kzl1 1234 5678',
        born: '01.04.2020',
        mother: '39807110000009',
        sire: 'Батыр',
        registered: day('2020-04-20'),
        bought: '2021-05-01',
      ),
    ]).added.single;
    expect((a.tag, a.inzh), ('0412', inzh1));
    expect((a.species, a.sex), (Species.cattle, Sex.female));
    expect((a.birthDate, a.birthApprox), (day('2020-04-01'), false));
    expect((a.motherTag, a.sireTag), ('KZL110000009', 'Батыр'));
    expect(
      (a.registeredDate, a.purchaseDate),
      (day('2020-04-20'), day('2021-05-01')),
    );
    expect((a.tagTemp, a.isExample, a.notes), (false, false, null));
  });

  test('a calf without a tag has a temporary number', () {
    final added = plan([
      row(tag: '0412/1', mother: '0412'),
      row(tag: '0413/1', mother: '0412'),
      row(tag: '0412/2', mother: '0412', inzh: inzh1),
      row(tag: '0412/3'),
    ]).added;
    expect(added.map((a) => a.tagTemp), [true, false, false, false]);
  });

  test('rows without an animal are not errors', () {
    final p = plan([
      row(species: null, sex: null),
      row(sex: null),
      row(tag: '-', inzh: 'нет', sex: '-'),
      row(tag: '0412'),
    ]);
    expect(p.errors, isEmpty);
    expect(p.added, hasLength(1));
  });

  group('the number', () {
    String tagOf(List<Object?> only) => plan([only]).added.single.tag;

    test('is the tag, or the serial number that is printed on it', () {
      expect(tagOf(row(tag: 412)), '412');
      expect(tagOf(row(inzh: inzh1)), '12345678');
      final both = plan([row(tag: 'KZL112345678')]).added.single;
      expect((both.tag, both.inzh), ('12345678', inzh1));
    });

    test('is wrong', () {
      final p = plan([
        row(),
        row(inzh: '12345678', tag: '1'),
        row(inzh: 'KZL11', tag: '2'),
        row(inzh: inzh1, tag: inzh2),
        row(inzh: 'KZL212345678', tag: '4'),
        row(tag: '4' * 41),
        row(tag: '4' * 40),
      ]);
      expect(errors(p), {
        2: RowError.noNumber,
        3: RowError.badInzh,
        4: RowError.badInzh,
        5: RowError.badInzh,
        6: RowError.badInzh,
        7: RowError.other,
      });
      expect(p.added, hasLength(1));
    });

    test('is already in the file', () {
      final p = plan([
        row(tag: '0412', inzh: inzh1),
        row(tag: '0413', inzh: inzh1),
        row(tag: '04 12'),
        row(tag: '0414', sex: null),
        row(tag: '0414'),
        row(inzh: inzh2),
        row(tag: '87654321'),
      ]);
      expect(errors(p), {
        3: RowError.repeated,
        4: RowError.repeated,
        // The first of them is not loaded.
        5: RowError.noSex,
        8: RowError.repeated,
      });
      expect(p.added.map((a) => a.tag), ['0412', '0414', '87654321']);
    });
  });

  group('the species', () {
    const names = ['Бирка', 'ИНЖ', 'Пол'];

    test('is told by the number in the state register', () {
      final rows = [
        [null, 'KZL112345678', 'ж'],
        [null, 'KZL287654321', 'ж'],
      ];
      final columns = findColumns(rowsOf([names, ...rows]));
      expect(needsSpecies(columns), isFalse);
      // Even when another one is chosen for the whole file.
      for (final chosen in [null, Species.sheep]) {
        expect(
          plan(rows, names: names, species: chosen).added.map((a) => a.species),
          [Species.cattle, Species.sheep],
        );
      }
    });

    test('is chosen for the whole file', () {
      final rows = [
        ['0412', null, 'ж'],
        ['0413', 'KZL112345678', 'ж'],
      ];
      expect(needsSpecies(findColumns(rowsOf([names, ...rows]))), isTrue);
      expect(errors(plan(rows, names: names)), {2: RowError.noSpecies});
      expect(
        plan(
          rows,
          names: names,
          species: Species.sheep,
        ).added.map((a) => a.species),
        [Species.sheep, Species.cattle],
      );
    });

    test('is not chosen when the file has it', () {
      final rows = [
        row(tag: '1', species: null),
        row(tag: '2', species: 'коза'),
      ];
      expect(needsSpecies(findColumns(rowsOf([_names, ...rows]))), isFalse);
      expect(errors(plan(rows, species: Species.cattle)), {
        2: RowError.noSpecies,
        3: RowError.noSpecies,
      });
    });
  });

  test('without the columns of the number and the sex every row is wrong', () {
    expect(
      errors(
        plan(
          [
            ['0412'],
          ],
          names: ['Бирка'],
          species: Species.cattle,
        ),
      ),
      {2: RowError.noSex},
    );
    expect(
      errors(
        plan(
          [
            ['ж', 'КРС'],
          ],
          names: ['Пол', 'Вид'],
        ),
      ),
      {2: RowError.noNumber},
    );
  });

  group('dates', () {
    test('that are approximate', () {
      final added = plan([
        row(tag: '1', born: '2021'),
        row(tag: '2', born: '01.04.2020', approx: 'да'),
        row(tag: '3', born: '01.04.2020', approx: 'нет'),
        row(tag: '4', approx: 'да'),
        row(tag: '5', born: '-'),
      ]).added;
      expect(added.map((a) => (a.birthDate, a.birthApprox)), [
        (day('2021-07-02'), true),
        (day('2020-04-01'), true),
        (day('2020-04-01'), false),
        (null, false),
        (null, false),
      ]);
    });

    test('that are wrong', () {
      final p = plan([
        row(tag: '1', born: '31.02.2020'),
        row(tag: '2', born: '26.12.2026'),
        row(tag: '3', registered: 'скоро'),
        row(tag: '4', registered: '2020'),
        row(tag: '5', bought: '26.12.2026'),
        // Before the birth.
        row(tag: '6', born: '02.04.2020', registered: '01.04.2020'),
        row(tag: '7', born: '02.04.2020', bought: '01.04.2020'),
        row(tag: '8', born: '02.04.2020', bought: '02.04.2020'),
        row(tag: '9', born: '2020', bought: '01.04.2020'),
      ]);
      expect(errors(p), {for (var i = 2; i <= 8; i++) i: RowError.badDate});
    });
  });

  group('a parent', () {
    AnimalDraft calf(
      List<List<Object?>> others, {
      Object? mother = inzh1,
      Object? sire,
      List<HerdEntry> herd = const [],
      List<HerdEntry> left = const [],
    }) => plan(
      [row(tag: 'calf', mother: mother, sire: sire), ...others],
      herd: herd,
      left: left,
    ).added.first;

    test('lower in the file is written by the tag', () {
      final a = calf([
        row(tag: '0412', inzh: inzh1),
        row(tag: '0508', inzh: inzh2, sex: 'самец'),
      ], sire: inzh2);
      expect((a.motherTag, a.sireTag), ('0412', '0508'));
    });

    test('in the herd is written by the tag', () {
      expect(calf([], herd: [entry('0412', inzh: inzh1)]).motherTag, '0412');
      // Only the serial number was written down as the tag.
      expect(calf([], herd: [entry('12345678')]).motherTag, '12345678');
      expect(
        calf([], herd: [entry('12345678', species: Species.sheep)]).motherTag,
        inzh1,
      );
    });

    test('is known by the tag on its card, not in the file', () {
      final herd = [entry('0412', born: '2020-04-01')];
      final others = [row(tag: 412, inzh: inzh1, born: '01.04.2020')];
      expect(calf(others, herd: herd).motherTag, '0412');
      expect(calf(others, herd: herd, mother: 412).motherTag, '0412');
    });

    test('can have left the herd', () {
      final left = [entry('0412', inzh: inzh1, left: '2026-01-01')];
      expect(calf([], left: left).motherTag, '0412');
    });

    test('can be written by the serial number alone', () {
      final others = [row(tag: '0412', inzh: inzh1)];
      expect(calf(others, mother: '12345678').motherTag, '0412');
      expect(calf(others, mother: '112345678').motherTag, '0412');
      final herd = [entry('0412', inzh: inzh1)];
      expect(calf([], herd: herd, mother: 12345678).motherTag, '0412');
    });

    test('is looked for in the file first', () {
      // The row is not loaded, but it says which animal is meant.
      expect(
        calf(
          [row(tag: '0412', inzh: inzh2)],
          herd: [entry('0412', inzh: inzh1)],
          mother: '0412',
        ).motherTag,
        inzh2,
      );
      expect(
        calf(
          [row(tag: '0500', inzh: inzh1)],
          herd: [
            entry('0412', inzh: inzh1),
            entry('0500'),
          ],
          mother: '0500',
        ).motherTag,
        '0412',
      );
      // She was sold, and her row says so.
      expect(
        calf([
          row(tag: '0412', inzh: inzh1, left: '01.01.2026'),
        ], mother: '0412').motherTag,
        '0412',
      );
    });

    test('that nobody knows stays as in the file', () {
      expect(calf([]).motherTag, inzh1);
      expect(calf([], mother: 'Бурёнка').motherTag, 'Бурёнка');
      expect(
        calf([row(tag: '0412', inzh: inzh1, sex: 'самец')]).motherTag,
        inzh1,
        reason: 'a mother is not a bull',
      );
      expect(
        calf([row(tag: '0412', inzh: inzh1, born: 'x')]).motherTag,
        inzh1,
        reason: 'that row is not loaded',
      );
      final twice = [entry('0412', inzh: inzh1), entry('0413', inzh: inzh1)];
      expect(calf([], herd: twice).motherTag, inzh1);
    });
  });

  group('an animal of the herd', () {
    test('is found by the state number whatever its tag is', () {
      final herd = [entry('0412', inzh: inzh1), entry('0413')];
      expect(
        fate(
          row(tag: '0413', inzh: inzh1),
          herd: herd,
        ),
        'same',
      );
      expect(
        fate(
          row(tag: '0413', inzh: inzh1, mother: '7'),
          herd: herd,
        ),
        '0412',
      );
    });

    test('is found by the tag', () {
      final herd = [entry('0412', born: '2020-04-01')];
      expect(fate(row(tag: '0412'), herd: herd), 'same');
      expect(
        fate(
          row(tag: '0412', inzh: inzh1),
          herd: herd,
        ),
        '0412',
      );
      // Someone could correct the sex after the last loading.
      expect(
        fate(
          row(tag: '0412', sex: 'самец'),
          herd: herd,
        ),
        'same',
      );
    });

    test('is found by the serial number that was written as the tag', () {
      final herd = [entry('12345678')];
      expect(
        fate(
          row(tag: '0412', inzh: inzh1),
          herd: herd,
        ),
        '12345678',
      );
      expect(fate(row(inzh: inzh1), herd: herd), '12345678');
      // Some write it with the digit of the species.
      expect(fate(row(inzh: inzh1), herd: [entry('112345678')]), '112345678');
      // Even when another animal has the tag.
      expect(
        fate(
          row(tag: '0412', inzh: inzh1),
          herd: [entry('0412'), ...herd],
        ),
        '12345678',
      );
      expect(
        fate(
          row(tag: '0412', inzh: inzh1),
          herd: [entry(inzh1)],
        ),
        inzh1,
      );
      expect(
        fate(
          row(tag: '0412', inzh: inzh1),
          herd: [entry('12345678', inzh: 'KZF112345678')],
        ),
        'new',
      );
    });

    test('has the tag of this row but is another one', () {
      expect(
        fate(
          row(tag: '0412', inzh: inzh2),
          herd: [entry('0412', inzh: inzh1)],
        ),
        'tagTaken',
      );
      expect(
        fate(
          row(tag: '0412'),
          herd: [entry('0412', species: Species.sheep)],
        ),
        'tagTaken',
      );
    });

    test('is one of two with the same tag', () {
      HerdEntry card(String id, Sex sex) =>
          HerdEntry(id: id, tag: '0412', species: Species.cattle, sex: sex);
      final herd = [card('bull', Sex.male), card('cow', Sex.female)];
      expect(
        fate(
          row(tag: '0412', mother: '7'),
          herd: herd,
        ),
        'cow',
      );
      expect(
        fate(row(tag: '0412'), herd: [...herd, card('cow 2', Sex.female)]),
        'tagTaken',
      );
    });

    test('is found by its old tag', () {
      final herd = [
        entry('0500', oldTags: ['0412'], born: '2020-04-01'),
      ];
      expect(
        fate(
          row(tag: '0412', born: '01.04.2020'),
          herd: herd,
        ),
        'same',
      );
      expect(fate(row(tag: '0412'), herd: herd), 'same');
      // The number was given to another animal.
      expect(
        fate(
          row(tag: '0412', born: '01.04.2021'),
          herd: herd,
        ),
        'new',
      );
      expect(
        fate(
          row(tag: '0412', sex: 'самец'),
          herd: herd,
        ),
        'new',
      );
    });

    test('is found when Excel has dropped the zeros of the tag', () {
      final herd = [entry('0412', born: '2020-04-01')];
      expect(fate(row(tag: 412), herd: herd), 'same');
      expect(fate(row(tag: '00412'), herd: herd), 'same');
      expect(fate(row(tag: 412, born: '01.04.2021'), herd: herd), 'new');
      expect(fate(row(tag: 412, sex: 'м'), herd: herd), 'new');
      final both = plan([row(tag: 412), row(tag: '0412')], herd: herd);
      expect((both.added.single.tag, both.same), ('412', 1));
    });

    test('is not found twice', () {
      final p = plan(
        [row(tag: '0500', inzh: inzh1), row(tag: '0412')],
        herd: [entry('0412', inzh: inzh1)],
      );
      expect(p.same, 1);
      expect(errors(p), {3: RowError.repeated});
    });
  });

  group('an animal that left the herd', () {
    final sold = [
      entry('0412', inzh: inzh1, born: '2020-04-01', left: '2026-01-01'),
    ];

    test('does not come back with an old list', () {
      for (final same in [
        row(tag: '0999', inzh: inzh1),
        row(tag: '0412', inzh: inzh1),
        row(tag: '0412', born: '01.04.2020'),
        row(tag: '0412', born: '2020'),
        row(tag: '0412'),
      ]) {
        expect(fate(same, left: sold), 'left');
      }
    });

    test('has given its tag to another one', () {
      for (final other in [
        row(tag: '0412', inzh: inzh2),
        row(tag: '0412', born: '01.04.2026'),
        row(tag: '0412', born: '2025'),
        row(tag: '0412', sex: 'самец'),
        row(tag: '0412', species: 'овца'),
      ]) {
        expect(fate(other, left: sold), 'new');
      }
      expect(
        fate(
          row(tag: '0412'),
          herd: [entry('0412')],
          left: sold,
        ),
        'same',
        reason: 'the one in the herd',
      );
    });

    test('is found by the other numbers that it had', () {
      final left = [
        entry('0500', oldTags: ['0412'], left: '2026-01-01'),
        entry('12345678', left: '2026-01-01'),
      ];
      expect(fate(row(tag: '0412'), left: left), 'left');
      expect(fate(row(tag: 500), left: left), 'left');
      expect(
        fate(
          row(tag: '7', inzh: inzh1),
          left: left,
        ),
        'left',
      );
    });

    test('can be told by the file', () {
      final p = plan([
        row(tag: '0412', left: '01.01.2026', born: 'x'),
        row(tag: '0412'),
        row(tag: '0413', left: '-'),
      ]);
      expect((p.left, p.added.length), (1, 2));
      expect(p.errors, isEmpty);
    });
  });

  test('an example is not an animal of the herd', () {
    final p = plan(
      [row(tag: '9001', mother: '9002'), row(tag: '0412')],
      herd: [
        entry('9001', example: true),
        entry('9002', example: true, inzh: inzh1),
      ],
    );
    expect(p.added.map((a) => a.tag), ['9001', '0412']);
    // It gives its tag to the real one.
    expect(p.examples, ['9001']);
  });
}
