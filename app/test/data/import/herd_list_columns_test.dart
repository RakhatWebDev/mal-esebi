import 'package:app/data/import/herd_list_columns.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'list_rows.dart';

void main() {
  group('a name of a column', () {
    const names = {
      ListField.tag: [
        'Бирка',
        '№ бирки',
        'Номер ушной бирки',
        'Инв. №',
        'Инвентарный номер',
        '№ животного',
        'Номер',
        'Сырға',
        'Сырға нөмірі',
        'Малдың нөмірі',
        '№ с/х животного',
        '№ телёнка',
        'Телёнок №',
        '№ ягнёнка',
        '№ овцы',
        'Саулық нөмірі',
        'Төлдің нөмірі',
        'Код животного',
      ],
      ListField.inzh: [
        'ИНЖ',
        'инж животного',
        'Индивидуальный номер животного (ИНЖ)',
        'Идентификационный номер',
        'Жеке нөмірі',
        'Жеке нөмірі (ИНЖ)',
        'Жеке номири',
      ],
      ListField.species: [
        'Вид',
        'Вид животного',
        'Вид с/х животных',
        'Түрі',
        'Малдың түрі',
        'Жануар түрі',
        'Вид животного (КРС/МРС)',
      ],
      ListField.sex: [
        'Пол',
        'ПОЛ',
        'Пол животного',
        'Половозрастная группа',
        'Жынысы',
      ],
      ListField.birthDate: [
        'Дата рождения',
        'Год рождения',
        'Рождён',
        'Д.р.',
        'Туған күні',
        'Туылған күні',
        'Туған жылы',
        'Дата рождения (примерно)',
        'Примерный год рождения',
        'Туған күні (шамамен)',
      ],
      ListField.birthApprox: ['Дата примерная', 'Күні шамамен'],
      ListField.mother: [
        'Мать',
        'ИНЖ матери',
        '№ бирки матери',
        'Енесі',
        'Енесінің жеке нөмірі',
        'Анасы',
      ],
      ListField.sire: [
        'Отец',
        'ИНЖ отца',
        'Бык-отец',
        'Бык-производитель',
        'Кличка отца',
        'Аталығы',
        'Әкесі',
        'Аталық бұқа',
      ],
      ListField.registered: [
        'Дата регистрации',
        'Дата регистрации в ИСЖ',
        'Дата постановки на учёт',
        'Дата присвоения ИНЖ',
        'Дата биркования',
        'Тіркелген күні',
        'Тіркеу күні',
      ],
      ListField.purchase: [
        'Дата покупки',
        'Дата приобретения',
        'Куплена',
        'Сатып алынған күні',
      ],
      ListField.left: [
        'Дата выбытия',
        'Выбыл',
        'Дата убытия',
        'Дата снятия с учёта',
        'Дата списания',
        'Списан',
        'Дата продажи',
        'Продано',
        'Дата падежа',
        'Падёж',
        'Пал',
        'Забой',
        'Дата забоя',
        'Шығарылған күні',
        'Есептен шығарылған күні',
        'Сатылған күні',
        'Сойылған күні',
        'Өлген күні',
        'Убой',
        'Дата убоя',
        'Дата реализации',
        'Дата выбраковки',
        'Дата гибели',
        'Погиб',
        'Сату күні',
        'Сою күні',
        'Есептен шығару күні',
      ],
      null: [
        '№',
        '№ п/п',
        'Р/с',
        'Р/с №',
        '№ р/с',
        'Порода',
        'Масть',
        'Кличка',
        'Группа',
        'Топ',
        'Примечание',
        'Возраст',
        'Дата',
        'Вес, кг',
        'Салмағы, кг',
        'Дата взвешивания',
        'Өлшенген күні',
        'Источник веса',
        'Причина выбытия',
        'Шығарылу себебі',
        'Порода матери',
        'Дата рождения матери',
        'Старая бирка',
        'Цвет бирки',
        'Вид прививки',
        'Дата вакцинации',
        'Место рождения',
        'Цена покупки',
        'Количество бирок',
        'Владелец',
        'Сатылған бағасы',
        'Причина продажи',
        'Цена продажи',
        'Вес при забое',
        'План продажи',
        'На продажу',
        'Ожидаемая дата выбытия',
        'Осеменена быком',
        'Бык (осеменение)',
        'Случка, бык',
        'Кем покрыта (бык)',
        'Индивидуальный идентификационный номер (ИИН)',
        'ЖСН (жеке сәйкестендіру нөмірі)',
        'Вид идентификации',
        'Прежний ИНЖ',
        'Убойный выход, %',
        'Цена реализации',
        'Сату бағасы',
        'На забой',
        'На убой',
        'На списание',
        'Сатылатын',
        'Сатылымға',
        'Союға',
        'Стельная от быка',
        'Закреплённый бык',
        'Бык в отаре',
        'Тип рождения',
        'Номер при рождении',
        'Без бирки',
        'Дата отёла',
        'Төлдеген күні',
        '',
      ],
    };
    for (final MapEntry(key: field, value: all) in names.entries) {
      for (final name in all) {
        test('$name: ${field?.name}', () => expect(fieldOf(name), field));
      }
    }

    test('without the Kazakh letters, as in a file from Windows', () {
      for (final all in names.values) {
        for (final name in all) {
          final damaged = name.replaceAll(
            RegExp('[әғқңөұүһ]', caseSensitive: false),
            '?',
          );
          expect(fieldOf(damaged), fieldOf(name), reason: damaged);
        }
      }
    });
  });

  group('the columns of a table', () {
    test('under a title, with the numbers of the columns', () {
      final table = rowsOf([
        ['Сведения о животных'],
        [null],
        ['№', 'ИНЖ', 'Пол', 'Порода', 'Дата рождения'],
        [1, 2, 3, 4, '5'],
        [1, 'KZL110000001', 'самка', 'x', CalendarDate(2020, 4, 1)],
      ]);
      final found = findColumns(table);
      expect(found.fields, {
        ListField.inzh: 1,
        ListField.sex: 2,
        ListField.birthDate: 4,
      });
      expect(found.names, {
        0: '№',
        1: 'ИНЖ',
        2: 'Пол',
        3: 'Порода',
        4: 'Дата рождения',
      });
      expect(found.animals.map((row) => row.number), [5]);
    });

    test('the first of two columns with the same thing', () {
      final found = findColumns(
        rowsOf([
          ['Номер', 'Бирка', 'Сырға', 'Мать', 'ИНЖ матери'],
          ['1', '0412', '0412', null, null],
        ]),
      );
      expect(found.fields, {ListField.tag: 1, ListField.mother: 3});
    });

    test('numbers of the state register under another name', () {
      for (final name in ['Номер', 'Бирка', 'Код', null]) {
        final found = findColumns(
          rowsOf([
            ['Пол', name],
            ['ж', 'KZL1 1000 0001'],
            ['ж', 39807110000002],
            ['ж', 'потеряна'],
          ]),
        );
        expect(found.fields, {
          ListField.sex: 0,
          ListField.inzh: 1,
        }, reason: name);
      }
    });

    // It would become the animal's own number.
    test('numbers of the state register of another animal', () {
      for (final name in [
        'Корова',
        'Сиыр',
        'Прежний ИНЖ',
        'Кто болел',
        'Номер коровы',
        'Индивидуальный номер коровы',
        '№ телёнка',
        'ИНЖ телёнка',
      ]) {
        final found = findColumns(
          rowsOf([
            ['Бирка', 'Пол', name],
            ['0412', 'ж', 'KZL110000001'],
          ]),
        );
        expect(found.fields, {
          ListField.tag: 0,
          ListField.sex: 1,
        }, reason: name);
      }
    });

    test('two columns about a parent', () {
      for (final (names, field) in [
        (['Мать', '№ матери'], ListField.mother),
        (['Кличка матери', 'Номер матери'], ListField.mother),
        (['Енесі', 'Енесінің нөмірі'], ListField.mother),
        (['Отец', '№ отца'], ListField.sire),
      ]) {
        final found = findColumns(
          rowsOf([
            ['Бирка', 'ИНЖ', 'Пол', ...names],
            ['0501', null, 'ж', 'Зорька', 'KZL110000001'],
            ['0502', null, 'ж', 'Майка', 'KZL110000002'],
          ]),
        );
        expect(found.fields, {
          ListField.tag: 0,
          ListField.inzh: 1,
          ListField.sex: 2,
          field: 4,
        }, reason: '$names');
      }
      // One name over two columns.
      final merged = findColumns(
        rowsOf([
          ['Бирка', 'Пол', 'Мать'],
          ['0501', 'ж', 'Зорька', 'KZL110000001'],
        ]),
      );
      expect(merged.fields, {
        ListField.tag: 0,
        ListField.sex: 1,
        ListField.mother: 2,
      });
    });

    test('the tags beside another number', () {
      for (final (names, numbers, fields) in [
        (
          ['Номер бирки', 'Инв. №'],
          ['KZL110000001', '0412'],
          {ListField.inzh: 0, ListField.tag: 1},
        ),
        (
          ['Номер животного', 'Бирка'],
          ['KZL110000001', '0412'],
          {ListField.inzh: 0, ListField.tag: 1},
        ),
        (['Код животного', 'Бирка'], ['000001234', '0412'], {ListField.tag: 1}),
        (['Номер', 'Индивидуальный номер'], ['1', '0412'], {ListField.tag: 1}),
        (['Нөмірі', 'ИНЖ'], [1, '0412'], {ListField.tag: 1}),
        // This one is not a counter.
        (['Номер', 'Индивидуальный номер'], ['0412', '77'], {ListField.tag: 0}),
        // And here it is all that there is.
        (
          ['Номер', 'Номер животного'],
          ['1', 'KZL110000001'],
          {ListField.inzh: 1},
        ),
      ]) {
        final found = findColumns(rowsOf([names, numbers]));
        expect(found.fields, fields, reason: '$names');
      }
    });

    test('the state register is under the second of similar names', () {
      final found = findColumns(
        rowsOf([
          ['Жеке нөмірі', 'ИНЖ', 'Пол'],
          ['850101300123', 'KZL110000001', 'ж'],
        ]),
      );
      expect(found.fields, {ListField.inzh: 1, ListField.sex: 2});
      final wrong = findColumns(
        rowsOf([
          ['Жеке нөмірі', 'Сырға', 'Жынысы'],
          ['850101300123', '0412', 'еркек'],
        ]),
      );
      expect(wrong.fields, {ListField.tag: 1, ListField.sex: 2});
    });

    test('a journal of births is about the calves', () {
      for (final (names, fields) in [
        (
          ['№ коровы', '№ телёнка', 'Пол телёнка', 'Дата рождения'],
          {
            ListField.mother: 0,
            ListField.tag: 1,
            ListField.sex: 2,
            ListField.birthDate: 3,
          },
        ),
        (
          ['Бирка коровы', 'Бирка телёнка', 'Пол', 'Дата рождения телёнка'],
          {
            ListField.mother: 0,
            ListField.tag: 1,
            ListField.sex: 2,
            ListField.birthDate: 3,
          },
        ),
        (
          ['Сиыр нөмірі', 'Бұзау нөмірі', 'Бұзаудың жынысы'],
          {ListField.mother: 0, ListField.tag: 1, ListField.sex: 2},
        ),
        // The calves have no numbers here: a person will see that.
        (
          ['ИНЖ коровы', 'Пол телёнка', 'Дата рождения телёнка'],
          {ListField.mother: 0, ListField.sex: 1, ListField.birthDate: 2},
        ),
        (
          ['№ коровы', 'Пол', 'Количество телят'],
          {ListField.tag: 0, ListField.sex: 1},
        ),
        (
          ['Корова №', 'Телёнок №', 'Пол', 'Дата рождения'],
          {
            ListField.mother: 0,
            ListField.tag: 1,
            ListField.sex: 2,
            ListField.birthDate: 3,
          },
        ),
        (
          ['Корова №', 'Телёнок', 'Пол', 'Дата отёла'],
          {
            ListField.mother: 0,
            ListField.tag: 1,
            ListField.sex: 2,
            ListField.birthDate: 3,
          },
        ),
        (
          ['№ овцы', '№ ягнёнка', 'Пол ягнёнка', 'Дата окота'],
          {
            ListField.mother: 0,
            ListField.tag: 1,
            ListField.sex: 2,
            ListField.birthDate: 3,
          },
        ),
        (
          ['Сиырдың нөмірі', 'Төлдің нөмірі', 'Төлдің жынысы', 'Төлдеген күні'],
          {
            ListField.mother: 0,
            ListField.tag: 1,
            ListField.sex: 2,
            ListField.birthDate: 3,
          },
        ),
        (
          ['Саулық нөмірі', 'Қозы нөмірі', 'Жынысы'],
          {ListField.mother: 0, ListField.tag: 1, ListField.sex: 2},
        ),
        // What is beside the cow is about her.
        (
          ['№ коровы', 'ИНЖ', 'Дата отёла', '№ телёнка', 'Пол телёнка'],
          {
            ListField.mother: 0,
            ListField.birthDate: 2,
            ListField.tag: 3,
            ListField.sex: 4,
          },
        ),
        (
          ['№ коровы', '№ телёнка', 'ИНЖ', 'Пол телёнка'],
          {
            ListField.mother: 0,
            ListField.tag: 1,
            ListField.inzh: 2,
            ListField.sex: 3,
          },
        ),
        (
          ['№ коровы', 'Год рождения коровы', '№ телёнка', 'Пол телёнка'],
          {ListField.mother: 0, ListField.tag: 2, ListField.sex: 3},
        ),
        (
          [
            '№ коровы',
            'Год рождения',
            'Дата отёла',
            '№ телёнка',
            'Пол телёнка',
          ],
          {
            ListField.mother: 0,
            ListField.birthDate: 2,
            ListField.tag: 3,
            ListField.sex: 4,
          },
        ),
        (
          [
            '№ коровы',
            'Дата рождения',
            'Дата отёла',
            '№ телёнка',
            'Пол телёнка',
            'Дата рождения телёнка',
          ],
          {
            ListField.mother: 0,
            ListField.tag: 3,
            ListField.sex: 4,
            ListField.birthDate: 5,
          },
        ),
        // It is not known whose tag it is.
        (
          ['Бирка', 'Пол телёнка', 'Дата отёла'],
          {ListField.sex: 1, ListField.birthDate: 2},
        ),
      ]) {
        final found = findColumns(
          rowsOf([
            names,
            [for (final (column, _) in names.indexed) '${column}x'],
          ]),
        );
        expect(found.fields, fields, reason: '$names');
      }
    });

    test('a list of cows can tell about their calves', () {
      for (final (names, fields) in [
        (
          ['Бирка', 'Пол', 'Дата рождения', 'Дата отёла', '№ телёнка'],
          {ListField.tag: 0, ListField.sex: 1, ListField.birthDate: 2},
        ),
        (
          ['№ телёнка', 'Бирка', 'Пол', 'Пол телёнка', 'Дата отёла'],
          {ListField.tag: 1, ListField.sex: 2},
        ),
        (
          ['№ коровы', 'Пол', 'Дата рождения', '№ телёнка', 'Пол телёнка'],
          {ListField.tag: 0, ListField.sex: 1, ListField.birthDate: 2},
        ),
        (['ИНЖ', 'Пол', '№ телёнка'], {ListField.inzh: 0, ListField.sex: 1}),
        // A list of calves.
        (
          ['№ телёнка', 'ИНЖ', 'Пол', 'Мать'],
          {
            ListField.tag: 0,
            ListField.inzh: 1,
            ListField.sex: 2,
            ListField.mother: 3,
          },
        ),
      ]) {
        final found = findColumns(
          rowsOf([
            names,
            [
              for (final (column, name) in names.indexed)
                name == 'ИНЖ' ? 'KZL110000001' : '${column}x',
            ],
          ]),
        );
        expect(found.fields, fields, reason: '$names');
      }
    });

    test('all that say that an animal has left', () {
      final found = findColumns(
        rowsOf([
          ['Бирка', 'Пал', 'Пол', 'Продан', 'Дата убоя'],
          ['0412', '+', 'ж'],
        ]),
      );
      expect(found.fields, {ListField.tag: 0, ListField.sex: 2});
      expect(found.left, {1, 3, 4});
      expect(found.withField(3, null).left, {1, 4});
      expect(found.withField(0, ListField.left).left, {0, 1, 3, 4});
      expect(found.withField(0, ListField.left).fields, {ListField.sex: 2});
      expect(found.withField(1, ListField.inzh).left, {3, 4});
      expect(found.withField(1, ListField.inzh).fields, {
        ListField.tag: 0,
        ListField.sex: 2,
        ListField.inzh: 1,
      });
    });

    test('the exact name of two similar ones', () {
      expect(
        findColumns(
          rowsOf([
            ['Бирка', 'Пол', 'Куплена', 'Дата покупки'],
            ['0412', 'ж', 'да', '01.04.2020'],
          ]),
        ).fields,
        {ListField.tag: 0, ListField.sex: 1, ListField.purchase: 3},
      );
    });

    test('an approximate date of birth', () {
      ListColumns of(List<String> names) => findColumns(
        rowsOf([
          names,
          ['0412', 'ж', '01.04.2020', 'да'],
        ]),
      );
      final only = of(['Бирка', 'Пол', 'Дата рождения (примерно)']);
      expect(only.fields[ListField.birthDate], 2);
      expect(only.isBirthApprox, isTrue);
      expect(of(['Бирка', 'Пол', 'Дата рождения']).isBirthApprox, isFalse);
      expect(of(['Бирка', 'Пол']).isBirthApprox, isFalse);
      for (final (names, date) in [
        (['Бирка', 'Пол', 'Дата рождения', 'Дата рождения примерная'], 2),
        (['Бирка', 'Пол', 'Дата рождения примерная', 'Дата рождения'], 3),
      ]) {
        final both = of(names);
        expect(both.fields[ListField.birthDate], date);
        expect(both.fields[ListField.birthApprox], 5 - date);
        expect(both.isBirthApprox, isFalse);
      }
    });

    test('names with dates among them, as in a journal of weights', () {
      for (final date in [CalendarDate(2026, 5, 1), '01.05.2026']) {
        final found = findColumns(
          rowsOf([
            ['Бирка', 'Пол', date],
            ['0412', 'ж', 380],
          ]),
        );
        expect(found.fields, {ListField.tag: 0, ListField.sex: 1});
        expect(found.animals.map((row) => row.number), [2]);
      }
    });

    test('tags in the column of the state register', () {
      List<List<Object?>> list(List<String> names) => [
        names,
        ['0412', 'ж', '7'],
        ['0413', 'ж', '8'],
      ];
      expect(findColumns(rowsOf(list(['ИНЖ', 'Пол']))).fields, {
        ListField.tag: 0,
        ListField.sex: 1,
      });
      expect(findColumns(rowsOf(list(['ИНЖ', 'Пол', 'Бирка']))).fields, {
        ListField.inzh: 0,
        ListField.sex: 1,
        ListField.tag: 2,
      }, reason: 'the tags are already found, so these numbers are wrong');
      expect(
        findColumns(
          rowsOf([
            ['ИНЖ', 'Пол'],
            [null, 'ж'],
          ]),
        ).fields,
        {ListField.inzh: 0, ListField.sex: 1},
      );
    });

    test('a list without names', () {
      for (final first in <List<Object?>>[
        ['0412', 'бык', CalendarDate(2020, 4, 1)],
        ['0412', 'бык', '01.04.2020'],
        ['0412', 'бык'],
        ['0412', 'самка', 'КРС'],
        ['KZL110000001', 'батыр'],
      ]) {
        final found = findColumns(rowsOf([first, first]));
        expect(found.names, isEmpty);
        expect(found.animals, hasLength(2));
      }
    });

    test('the row of an animal is not the row with the names', () {
      final animals = <List<Object?>>[
        ['0412', 'корова', '12.03.2019'],
        ['0413', 'корова'],
        ['0500', 'бык', '12.03.2019', 'куплен в Уральске'],
        ['0501', 'телёнок', CalendarDate(2026, 3, 1), 'куплен'],
        ['нет бирки', 'бык', '12.03.2019', 'куплен'],
        ['0502', 'бұқа', '12.03.2019', 'сатып алынған'],
        ['0414', 'корова', '12.03.2019', 'пол бирки оторвано'],
      ];
      expect(findColumns(rowsOf(animals)).animals, hasLength(7));
      expect(findColumns(rowsOf(animals)).names, isEmpty);
      for (final names in [
        ['Кто', 'Какой', 'Когда', 'Заметка'],
        ['Бирка', 'Кто', 'Когда', 'Заметка'],
      ]) {
        final found = findColumns(rowsOf([names, ...animals]));
        expect(found.animals, hasLength(7), reason: '$names');
        expect(found.names.values, names);
      }
      // What is above the names is not about one animal.
      final counted = findColumns(
        rowsOf([
          ['Коровы', 120, 'Быки', 5],
          ['Бирка', 'Пол', 'Дата рождения'],
          ...animals,
        ]),
      );
      expect(counted.animals, hasLength(7));
      expect(counted.fields, hasLength(3));
    });

    test('names that nobody knows', () {
      final found = findColumns(
        rowsOf([
          ['Мой список'],
          ['Кто', 'Какой', 'Когда'],
          ['0412', 'самка', '01.04.2020'],
        ]),
      );
      expect(found.fields, isEmpty);
      expect(found.names, {0: 'Кто', 1: 'Какой', 2: 'Когда'});
      expect(found.animals.map((row) => row.number), [3]);
    });

    test('nothing under the names', () {
      final found = findColumns(
        rowsOf([
          ['Бирка', 'Пол'],
        ]),
      );
      expect(found.animals, isEmpty);
    });
  });

  test('a person can correct the columns', () {
    final found = findColumns(
      rowsOf([
        ['Бирка', null, 'Пол'],
        ['0412', 'x', 'ж', null, 'y'],
      ]),
    );
    expect(found.columns, [0, 1, 2, 4]);

    // A field is only in one column.
    final moved = found.withField(1, ListField.tag);
    expect(moved.fields, {ListField.tag: 1, ListField.sex: 2});
    expect((moved.names, moved.animals), (found.names, found.animals));
    // And a column has only one field.
    expect(moved.withField(2, ListField.inzh).fields, {
      ListField.tag: 1,
      ListField.inzh: 2,
    });
    expect(moved.withField(1, null).fields, {ListField.sex: 2});
    expect(moved.withField(0, null).fields, moved.fields);
  });
}
