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
      ListField.left: ['Дата выбытия', 'Выбыл', 'Шығарылған күні'],
      null: [
        '№',
        '№ п/п',
        'Р/с',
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
