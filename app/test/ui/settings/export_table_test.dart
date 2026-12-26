import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/settings/export_table.dart';
import 'package:flutter_test/flutter_test.dart';

import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  final today = day('2026-12-26');

  Weighing weighing({
    required double kg,
    WeighingSource source = WeighingSource.scale,
    double? kgLow,
    double? kgHigh,
  }) => Weighing(
    id: 'w',
    farmId: 'farm',
    animalId: 'a',
    date: day('2026-12-20'),
    kg: kg,
    kgLow: kgLow,
    kgHigh: kgHigh,
    source: source,
    createdAt: noon,
  );

  List<List<Object?>> table(
    List<HerdEntry> herd, {
    List<HerdEntry> left = const [],
    String language = 'ru',
  }) => herdTable(
    texts(language),
    herd: herd,
    left: left,
    today: today,
    settings: const FarmSettings(),
  );

  final cow = HerdEntry(
    id: 'a',
    tag: '0412',
    species: Species.cattle,
    sex: Sex.female,
    birthDate: day('2021-10-20'),
    birthApprox: true,
    motherTag: '0077',
    sireTag: 'Буран',
    sireNo: 'KZ-7788',
    inzh: 'KZL112345678',
    lastWeighing: weighing(kg: 512.5),
  );

  test('has everything about an animal under the names of the columns', () {
    final [names, row] = table([cow]);
    expect(Map.fromIterables(names, row), {
      'Бирка': '0412',
      'Вид': 'КРС',
      'Пол': 'Самка',
      'Группа': 'Корова',
      'Дата рождения': day('2021-10-20'),
      'Дата примерная': 'да',
      'Мать': '0077',
      'Отец': 'Буран, KZ-7788',
      'ИНЖ': 'KZL112345678',
      'Вес, кг': 512.5,
      'Дата взвешивания': day('2026-12-20'),
      'Источник веса': 'с весов',
      'Дата выбытия': null,
      'Причина выбытия': null,
    });
  });

  test('is in Kazakh when the app is', () {
    final [names, row] = table([cow], language: 'kk');
    expect(names, [
      'Сырға',
      'Түрі',
      'Жынысы',
      'Топ',
      'Туған күні',
      'Күні шамамен',
      'Енесі',
      'Аталығы',
      'Жеке нөмірі',
      'Салмағы, кг',
      'Өлшенген күні',
      'Салмақ көзі',
      'Шығарылған күні',
      'Шығарылу себебі',
    ]);
    expect(row[3], 'Сиыр');
  });

  test('leaves unknown things empty', () {
    final [_, row] = table([
      const HerdEntry(id: 'b', tag: '7', species: Species.sheep, sex: Sex.male),
    ]);
    expect(row, ['7', 'Овца', 'Самец', 'Овца', ...List.filled(10, null)]);
  });

  test('has no examples', () {
    expect(
      table([
        const HerdEntry(
          id: 'e',
          tag: '9001',
          species: Species.cattle,
          sex: Sex.female,
          isExample: true,
        ),
        cow,
      ]).skip(1).map((row) => row.first),
      ['0412'],
    );
  });

  test('a weight by photo comes with its range', () {
    final [names, row] = table([
      HerdEntry(
        id: 'c',
        tag: '1',
        species: Species.cattle,
        sex: Sex.male,
        lastWeighing: weighing(
          kg: 410,
          kgLow: 370,
          kgHigh: 450,
          source: WeighingSource.photo,
        ),
      ),
    ]);
    expect(row[names.indexOf('Источник веса')], 'по фото (370–450\u00a0кг)');
  });

  test('the herd goes by tag, the ones that left are after it', () {
    HerdEntry steer(String tag, {CalendarDate? left}) => HerdEntry(
      id: tag,
      tag: tag,
      species: Species.cattle,
      sex: Sex.male,
      birthDate: day('2025-01-01'),
      leftDate: left,
      leftReason: left == null ? null : LeftReason.sold,
    );
    final rows = table(
      [steer('1200'), steer('9')],
      left: [
        steer('3', left: day('2026-12-01')),
        // It was a calf on that day.
        steer('2', left: day('2025-12-01')),
      ],
    ).skip(1).toList();
    expect(rows.map((row) => row.first), ['9', '1200', '3', '2']);
    expect(rows.map((row) => row[3]), ['Бычок', 'Бычок', 'Бычок', 'Телёнок']);
    expect(rows.last.skip(12), [day('2025-12-01'), 'Продажа']);
  });
}
