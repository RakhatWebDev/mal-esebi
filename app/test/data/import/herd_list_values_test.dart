import 'package:app/data/import/herd_list_values.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a number of an animal', () {
    for (final (cell, number) in <(Object?, String?)>[
      ('0412', '0412'),
      ('№ 0412', '0412'),
      ('№0412', '0412'),
      (412, '412'),
      (412.0, '412'),
      (39807110000005, '39807110000005'),
      (3.9807110000005E13, '39807110000005'),
      (12.5, '12.5'),
      ('A-12 / 3', 'A-12 / 3'),
      ('Н 12', 'Н 12'),
      ('Батыр', 'Батыр'),
      (CalendarDate(2026, 5, 12), '12.05.2026'),
      for (final nothing in ['-', '—', '№', '?', 'нет', 'Нет', 'жоқ', 'н/д'])
        (nothing, null),
      ('#412', '412'),
      ('Незабудка', 'Незабудка'),
      ('Нелли', 'Нелли'),
      ('10', '10'),
      for (final nothing in [
        'неизвестно', 'неизв.', 'белгісіз', 'не указан', 'Не известен', //
        'отсутствует', 'нету', 'б/н', 'без номера', '#Н/Д', '#N/A', '#ССЫЛКА!',
        '#ДЕЛ/0!', '#VALUE!', '0', '000', 0, 0.0, 'ЛОЖЬ', 'FALSE',
        'б/б', 'без бирки', 'сырғасыз', '01.01.0001 0:00:00', '0001-01-01', //
        '00.00.0000', '00.01.1900', CalendarDate(1899, 12, 30),
      ])
        (nothing, null),
      (null, null),
    ]) {
      expect(numberOf(cell), number, reason: '$cell');
    }
  });

  test('a number in the state register', () {
    for (final (text, inzh) in [
      ('KZL112345678', 'KZL112345678'),
      ('KZL2123456789', 'KZL2123456789'),
      ('kz l1 1234-5678', 'KZL112345678'),
      // Russian letters that look the same.
      ('КZL112345678', 'KZL112345678'),
      ('КZВ112345678', 'KZB112345678'),
      ('39807112345678', 'KZL112345678'),
      ('KZL11234567', null),
      ('KZL312345678', null),
      ('112345678', null),
      ('0412', null),
    ]) {
      expect(inzhOf(text), inzh, reason: text);
    }
  });

  group('words', () {
    const sexes = {
      Sex.female: [
        'самка', 'Самки', 'Ж', 'ж.', 'жен.', 'женский', 'корова', 'Тёлка', //
        'телка 2 лет', 'тёлочка', 'нетель', 'матка', 'овцематка', 'ярка',
        'Ұрғашы', 'ургашы', '?р?ашы', 'сиыр', 'қашар', 'құнажын', 'саулық',
        'f', 'Female', 'корова (самка)',
      ],
      Sex.male: [
        'самец', 'Самцы', 'М', 'муж', 'мужской', 'бык', 'Бык-производитель', //
        'бычок', 'вол', 'баран', 'валух', 'еркек', 'Еркек', 'бұқа', '?ош?ар',
        'бұқашық', 'өгіз', 'қошқар', 'm', 'male',
      ],
      null: [
        'телёнок', 'овца', 'бұзау', 'КРС', 'м/ж', 'корова и бык', '-', '?', //
        'мука', 'жеребец',
      ],
    };
    for (final MapEntry(key: sex, value: all) in sexes.entries) {
      for (final text in all) {
        test('$text: ${sex?.name}', () => expect(sexOf(text), sex));
      }
    }

    const species = {
      Species.cattle: [
        'КРС', 'крс', 'Крупный рогатый скот', 'корова', 'бык', 'телёнок', //
        'Тёлка', 'ІҚМ', 'І?М', 'Ірі қара мал', 'Мүйізді ірі қара', 'iрi қара',
        'сиыр', 'бұзау', 'тана', 'cattle',
      ],
      Species.sheep: [
        'Овца', 'овцы', 'баран', 'ягнёнок', 'МРС', 'Мелкий рогатый скот', //
        'Қой', 'қойлар', '?ой', 'қозы', 'тоқты', 'Ұсақ мал', 'sheep',
      ],
      null: [
        'Коза', 'козы', 'ешкі', 'МРС (козы)', 'лошадь', 'Жылқы', 'верблюд', //
        'КРС, овцы', 'Казахская белоголовая', '2', '-',
      ],
    };
    for (final MapEntry(key: kind, value: all) in species.entries) {
      for (final text in all) {
        test('$text: ${kind?.name}', () => expect(speciesOf(text), kind));
      }
    }

    test('a species that the app does not keep', () {
      for (final text in ['Коза', 'ешкі', 'МРС (козы)', 'лошадь', 'түйе']) {
        expect(isOtherSpecies(text), isTrue, reason: text);
      }
      for (final text in ['КРС', 'Казахская белоголовая', 'КРС, овцы', null]) {
        expect(isOtherSpecies(text), isFalse, reason: text);
      }
    });

    test('yes', () {
      for (final text in [
        'да', 'Да', 'иә', 'и?', '+', '1', 'примерно', '✓', '√', '☑', 'V', //
      ]) {
        expect(isYes(text), isTrue, reason: text);
      }
      for (final text in ['нет', 'жоқ', '0', '-', '☐', null]) {
        expect(isYes(text), isFalse, reason: text);
      }
    });
  });

  group('a date', () {
    final today = CalendarDate(2026, 12, 25);
    ListDate? read(Object cell) => dateOf(cell, today);
    (CalendarDate, bool)? short(ListDate? date) =>
        date == null ? null : (date.day, date.approx);

    test('of a day', () {
      for (final cell in <Object>[
        CalendarDate(2026, 3, 5),
        '05.03.2026',
        '5.3.2026',
        '5.3.26',
        '05/03/2026',
        '05-03-2026',
        '05,03,2026',
        '05.03.2026 г.',
        '05.03.2026 0:00:00',
        '2026-03-05',
        '2026-03-05T00:00:00',
        '2026.03.05',
        46086, // How Excel keeps it in a cell without a format.
      ]) {
        expect(short(read(cell)), (
          CalendarDate(2026, 3, 5),
          false,
        ), reason: '$cell');
      }
      expect(read('31.12.98')?.day, CalendarDate(1998, 12, 31));
      expect(read('25.12.2026')?.day, today);
    });

    test('with the month first', () {
      for (final (cell, date) in <(Object, CalendarDate?)>[
        ('3/5/2026', CalendarDate(2026, 3, 5)),
        ('12/25/2026', CalendarDate(2026, 12, 25)),
        ('25/12/2026', null),
        // Only with this sign dates are written so.
        ('05.03.2026', CalendarDate(2026, 3, 5)),
        (CalendarDate(2026, 3, 5), CalendarDate(2026, 3, 5)),
      ]) {
        expect(
          dateOf(cell, today, isMonthFirst: true)?.day,
          date,
          reason: '$cell',
        );
      }
      for (final (cells, isMonthFirst) in <(List<Object>, bool)>[
        (['3/5/2026', '12/25/2026'], true),
        (['12/25/26'], true),
        (['3/5/2026', '4/5/2026'], false),
        (['25/12/2026', '12/25/2026'], false),
        (['12.25.2026'], false),
        ([CalendarDate(2026, 3, 5), 5], false),
        ([], false),
      ]) {
        expect(areMonthFirst(cells), isMonthFirst, reason: '$cells');
      }
    });

    test('of a month or a year is the middle of it, approximately', () {
      for (final (cell, middle) in <(Object, CalendarDate)>[
        ('2021', CalendarDate(2021, 7, 2)),
        (2021, CalendarDate(2021, 7, 2)),
        ('2021 г.', CalendarDate(2021, 7, 2)),
        ('2021 жыл', CalendarDate(2021, 7, 2)),
        ('03.2024', CalendarDate(2024, 3, 16)),
        ('2024-03', CalendarDate(2024, 3, 16)),
        // It was not born in the future.
        ('2026', CalendarDate(2026, 6, 29)),
        ('12.2026', CalendarDate(2026, 12, 13)),
      ]) {
        expect(short(read(cell)), (middle, true), reason: '$cell');
      }
    });

    test('has the time in which it can be', () {
      for (final (cell, first, last) in <(Object, String, String)>[
        ('05.03.2026', '2026-03-05', '2026-03-05'),
        ('03.2026', '2026-03-01', '2026-03-31'),
        ('12.2025', '2025-12-01', '2025-12-31'),
        // The whole year, so it does not depend on when the list is loaded.
        ('2026', '2026-01-01', '2026-12-31'),
      ]) {
        final date = read(cell)!;
        expect(
          (date.first, date.last),
          (CalendarDate.fromJson(first), CalendarDate.fromJson(last)),
          reason: '$cell',
        );
      }
    });

    test('that is not possible', () {
      for (final cell in <Object>[
        '31.02.2026',
        '12/25/2026',
        '26.12.2026',
        '2027',
        '01.2027',
        '13.2026',
        '01.01.1970',
        '0001-01-01',
        CalendarDate(1900, 1, 1),
        5,
        '5 лет',
        'весной',
        '05.03.202',
        '105.03.2026',
      ]) {
        expect(read(cell), isNull, reason: '$cell');
      }
    });
  });
}
