import 'dart:convert';
import 'dart:typed_data';

import 'package:app/data/export/phone_files.dart';
import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/common/app_card.dart';
import 'package:app/ui/herd/herd_screen.dart';
import 'package:app/ui/reports/movement_report.dart';
import 'package:app/ui/reports/movement_screen.dart';
import 'package:app/ui/reports/share_report.dart';
import 'package:app/ui/settings/share_text.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

/// The other apps of the phone. The browser on it cannot share a table.
class _PhoneFiles implements PhoneFiles {
  final shared = <(String name, Uint8List bytes)>[];

  @override
  Future<ShareOutcome> share({
    required String name,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    shared.add((name, bytes));
    return ShareOutcome.downloaded;
  }

  @override
  Future<Uint8List?> choose() => throw UnimplementedError();
}

/// «Движение за месяц».
void main() {
  final l10n = texts('ru');
  late List<String> sentTexts;
  late _PhoneFiles files;

  setUp(() {
    sentTexts = [];
    files = _PhoneFiles();
  });

  /// Every way to come and to leave, in two months, of both species.
  Future<FakeFarm> herd() async {
    final farm = FakeFarm(now: () => noon);
    Future<void> leave(
      String id,
      String date,
      LeftReason reason, {
      double? kg,
      int? price,
    }) => farm.animals.leave(
      id,
      date: day(date),
      reason: reason,
      kg: kg,
      salePrice: price,
    );
    await farm.addAnimal('0412');
    await farm.addAnimal('0413', born: null);
    await farm.addAnimal('0601', born: '2026-12-10');
    await farm.addAnimal('0602', sex: Sex.male, born: '2026-11-10');
    await farm.addAnimal('0603', born: '2025-01-01', bought: '2026-12-05');
    final sold = await farm.addAnimal(
      '0508',
      sex: Sex.male,
      born: '2025-03-01',
      inzh: 'KZL112345678',
    );
    await leave(sold, '2026-12-20', LeftReason.sold, kg: 412.5, price: 350000);
    final weighedBefore = await farm.addAnimal(
      '0509',
      sex: Sex.male,
      born: '2025-03-01',
      weighed: WeighingDraft(
        date: day('2026-12-01'),
        kg: 380,
        source: WeighingSource.photo,
        kgLow: 340,
        kgHigh: 420,
      ),
    );
    await leave(weighedBefore, '2026-12-20', LeftReason.sold);
    final dead = await farm.addAnimal('0601/1', born: '2026-12-11');
    await leave(dead, '2026-12-12', LeftReason.died);
    final lost = await farm.addAnimal('0510', sex: Sex.male);
    await leave(lost, '2026-11-20', LeftReason.lost);
    await farm.addAnimal('0120', species: Species.sheep);
    final mutton = await farm.addAnimal('0121', species: Species.sheep);
    await leave(mutton, '2026-12-24', LeftReason.slaughtered, kg: 61);
    return farm;
  }

  Future<void> openReport(
    WidgetTester tester, {
    FakeFarm? farm,
    String language = 'ru',
  }) async {
    final l10n = texts(language);
    await pumpApp(
      tester,
      farm: farm ?? await herd(),
      language: language,
      // The whole report without scrolling.
      size: const Size(393, 1700),
      overrides: [
        shareTextProvider.overrideWithValue((text, {required origin}) async {
          sentTexts.add(text);
        }),
        phoneFilesProvider.overrideWithValue(files),
      ],
    );
    await openTab(tester, l10n.tabHerd);
    await press(tester, find.textContaining('${l10n.filterLeft} '));
    await pressText(tester, l10n.movementTitle);
    expect(find.byType(MovementScreen), findsOneWidget);
  }

  Finder card(String species) =>
      find.ancestor(of: find.text(species), matching: find.byType(AppCard));

  /// The heads on the row [code] of the card of [species].
  int heads(WidgetTester tester, String species, String code, [String? lang]) {
    final row = find.ancestor(
      of: find.descendant(
        of: card(species),
        matching: find.text(texts(lang ?? 'ru').movementRow(code)),
      ),
      matching: find.byType(Row),
    );
    final numbers = tester.widgetList<Text>(
      find.descendant(of: row.first, matching: find.byType(Text)),
    );
    return int.parse(numbers.last.data!.split(' ').first);
  }

  for (final (language, months, text, table) in [
    (
      'ru',
      ['декабрь 2026', 'ноябрь 2026'],
      '''
Движение за месяц: декабрь 2026

КРС
На начало месяца: 5 голов
Родилось: 2 головы
№ 0601 · 10.12.2026
№ 0601/1 · 11.12.2026
Куплено: 1 голова
№ 0603 · 05.12.2026
Продано: 2 головы
№ 0508 · KZL112345678 · 20.12.2026 · 412,5 кг · Цена: 350 000 ₸
№ 0509 · 20.12.2026 · 380 кг (340–420 кг), по фото, 01.12.2026
Пало: 1 голова
№ 0601/1 · 12.12.2026
На конец месяца: 5 голов

Овцы
На начало месяца: 2 головы
Забито: 1 голова
№ 0121 · 24.12.2026 · 61 кг
На конец месяца: 1 голова''',
      [
        [
          'декабрь 2026',
          'Дата',
          'Вид',
          'Пол',
          'Бирка',
          'ИНЖ',
          'Дата рождения',
          'Вес, кг',
          'Дата взвешивания',
          'Источник веса',
          'Цена, ₸',
        ],
        ['Родилось', '0601'],
        ['Родилось', '0601/1'],
        ['Куплено', '0603'],
        ['Продано', '0508'],
        ['Продано', '0509'],
        ['Пало', '0601/1'],
        ['Забито', '0121'],
      ],
    ),
    (
      'kk',
      ['желтоқсан 2026', 'қараша 2026'],
      '''
Бір айдағы мал қозғалысы: желтоқсан 2026

ІҚМ
Ай басында: 5 бас
Туғаны: 2 бас
№ 0601 · 10.12.2026
№ 0601/1 · 11.12.2026
Сатып алынғаны: 1 бас
№ 0603 · 05.12.2026
Сатылғаны: 2 бас
№ 0508 · KZL112345678 · 20.12.2026 · 412,5 кг · Бағасы: 350 000 ₸
№ 0509 · 20.12.2026 · 380 кг (340–420 кг), фото бойынша, 01.12.2026
Өлгені: 1 бас
№ 0601/1 · 12.12.2026
Ай соңында: 5 бас

Қойлар
Ай басында: 2 бас
Сойылғаны: 1 бас
№ 0121 · 24.12.2026 · 61 кг
Ай соңында: 1 бас''',
      [
        [
          'желтоқсан 2026',
          'Күні',
          'Түрі',
          'Жынысы',
          'Сырға',
          'Жеке нөмірі',
          'Туған күні',
          'Салмағы, кг',
          'Өлшенген күні',
          'Салмақ көзі',
          'Бағасы, ₸',
        ],
        ['Туғаны', '0601'],
        ['Туғаны', '0601/1'],
        ['Сатып алынғаны', '0603'],
        ['Сатылғаны', '0508'],
        ['Сатылғаны', '0509'],
        ['Өлгені', '0601/1'],
        ['Сойылғаны', '0121'],
      ],
    ),
  ]) {
    final l10n = texts(language);

    group(language, () {
      testWidgets('heads of a month, cattle and sheep apart', (tester) async {
        await openReport(tester, language: language);
        expect(find.text(months.first), findsOneWidget);
        final cattle = l10n.species('cattle');
        final sheep = l10n.groupPlural('sheep');
        for (final (code, ofCattle, ofSheep) in [
          ('start', 5, 2),
          ('born', 2, 0),
          ('bought', 1, 0),
          ('sold', 2, 0),
          ('slaughtered', 0, 1),
          ('died', 1, 0),
          ('lost', 0, 0),
          ('end', 5, 1),
        ]) {
          expect(heads(tester, cattle, code, language), ofCattle, reason: code);
          expect(heads(tester, sheep, code, language), ofSheep, reason: code);
        }

        // Who they are is behind the number.
        expect(find.textContaining('№ 0603'), findsNothing);
        await press(tester, find.text(l10n.movementRow('bought')).first);
        expect(find.text('№ 0603 · 05.12.2026'), findsOneWidget);

        await press(tester, find.byTooltip(l10n.monthPrevious));
        expect(find.text(months.last), findsOneWidget);
        expect(find.textContaining('№ 0603'), findsNothing);
        expect(heads(tester, cattle, 'start', language), 5);
        expect(heads(tester, cattle, 'born', language), 1);
        expect(heads(tester, cattle, 'lost', language), 1);
        expect(heads(tester, cattle, 'end', language), 5);
        // Nothing has changed among the sheep.
        expect(find.text(l10n.movementEmpty), findsOneWidget);
        expect(heads(tester, sheep, 'end', language), 2);
      });

      testWidgets('is sent as a text and as a table', (tester) async {
        final farm = await herd();
        await openReport(tester, farm: farm, language: language);
        await pressText(tester, l10n.shareText);
        String plain(String text) => text.replaceAll('\u00a0', ' ');
        expect(plain(sentTexts.single), text);
        await pressText(tester, l10n.shareTable);
        final (name, bytes) = files.shared.single;
        expect(name, 'mal-esebi-movement-2026-12.xlsx');
        final cells = utf8.decode(
          ZipDecoder()
              .decodeBytes(bytes)
              .findFile('xl/sharedStrings.xml')!
              .readBytes()!,
        );
        // The zero of the tag is kept.
        expect(cells, contains('>0508<'));

        final month = day('2026-12-01');
        final rows = movementTable(
          l10n,
          month,
          speciesMovements(
            month,
            herd: await farm.herd,
            left: await now(farm.animals.watchLeft()),
          ),
        );
        expect(rows.first, table.first);
        expect([
          for (final row in rows.skip(1)) [row[0], row[4]],
        ], table.skip(1));
        expect(rows[4], [
          l10n.movementRow('sold'),
          day('2026-12-20'),
          l10n.species('cattle'),
          l10n.sex('m'),
          '0508',
          'KZL112345678',
          day('2025-03-01'),
          412.5,
          day('2026-12-20'),
          l10n.weightSource('scale'),
          350000,
        ]);
        expect(
          plain('${rows[5][9]}'),
          '${l10n.weightSource('photo')}, 340–420 кг',
        );
        expect(rows[1].skip(7), [null, null, null, null]);
      });

      testWidgets('a farm without animals', (tester) async {
        final farm = FakeFarm(now: () => noon);
        final id = await farm.addAnimal('0412', born: '2026-12-01');
        await farm.animals.leave(
          id,
          date: day('2026-12-24'),
          reason: LeftReason.sold,
        );
        await openReport(tester, farm: farm, language: language);
        expect(heads(tester, l10n.species('cattle'), 'end', language), 0);
        expect(find.text(l10n.groupPlural('sheep')), findsNothing);
        await press(tester, find.byTooltip(l10n.monthPrevious));
        expect(find.text(l10n.movementEmpty), findsOneWidget);
        expect(find.byType(AppCard), findsNothing);
        expect(find.byType(ShareReport), findsNothing);
      });
    });
  }

  testWidgets('agrees with the counters of the herd in every month', (
    tester,
  ) async {
    final farm = await herd();
    await openReport(tester, farm: farm);
    const species = ['КРС', 'Овцы'];
    int all(String code) =>
        species.fold(0, (sum, name) => sum + heads(tester, name, code));

    final total = (await farm.herd).length;
    expect(all('end'), total);
    int? startOfNext;
    for (var month = 0; month < 3; month++) {
      for (final name in species) {
        int of(String code) => heads(tester, name, code);
        if (find
            .descendant(of: card(name), matching: find.text(l10n.movementEmpty))
            .evaluate()
            .isNotEmpty) {
          expect(of('start'), of('end'));
          continue;
        }
        expect(
          of('start') +
              of('born') +
              of('bought') -
              of('sold') -
              of('slaughtered') -
              of('died') -
              of('lost'),
          of('end'),
          reason: '$name, $month months ago',
        );
      }
      expect(all('end'), startOfNext ?? total);
      startOfNext = all('start');
      await press(tester, find.byTooltip(l10n.monthPrevious));
    }

    await openTab(tester, l10n.tabHerd);
    await tester.scrollUntilVisible(
      find.text('${l10n.filterAll} $total'),
      -100,
      scrollable: find.byType(Scrollable).at(1),
    );
    expect(find.text('${l10n.filterAll} $total'), findsOneWidget);
  });

  testWidgets('a change is shown at once', (tester) async {
    final farm = await herd();
    await openReport(tester, farm: farm);
    await farm.animals.leave(
      '0412-f',
      date: day('2026-12-25'),
      reason: LeftReason.lost,
    );
    await farm.animals.returnToHerd('0121-f');
    await tester.pumpAndSettle();
    expect(heads(tester, 'КРС', 'lost'), 1);
    expect(heads(tester, 'КРС', 'end'), 4);
    expect(heads(tester, 'Овцы', 'end'), 2);
  });

  testWidgets('there is no month after the current one', (tester) async {
    await openReport(tester);
    IconButton next() => tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.chevron_right),
        matching: find.byType(IconButton),
      ),
    );
    expect(next().onPressed, isNull);
    await press(tester, find.byTooltip(l10n.monthPrevious));
    await press(tester, find.byTooltip(l10n.monthNext));
    expect(find.text('декабрь 2026'), findsOneWidget);
    expect(next().onPressed, isNull);
    for (var i = 0; i < 12; i++) {
      await press(tester, find.byTooltip(l10n.monthPrevious));
    }
    expect(find.text('декабрь 2025'), findsOneWidget);
  });

  testWidgets('Back returns to those that left', (tester) async {
    await openReport(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HerdScreen), findsOneWidget);
    expect(find.text(l10n.movementTitle), findsOneWidget);
  });
}
