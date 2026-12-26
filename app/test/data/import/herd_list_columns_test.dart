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
      for (final name in ['Корова', 'Сиыр', 'Прежний ИНЖ', 'Кто болел']) {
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
