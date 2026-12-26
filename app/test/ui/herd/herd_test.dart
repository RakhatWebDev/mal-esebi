import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/common/animal_row.dart';
import 'package:app/ui/herd/herd_filters.dart';
import 'package:app/ui/herd/herd_screen.dart';
import 'package:app/ui/shell/app_bottom_bar.dart';
import 'package:app/ui/shell/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  final l10n = texts('ru');
  // The framework has this text in both languages.
  final clear = find.byTooltip('Удалить текст');

  Future<FakeFarm> pumpHerd(
    WidgetTester tester, {
    FakeFarm? farm,
    String language = 'ru',
  }) async {
    final data = await pumpApp(
      tester,
      farm: farm ?? await sampleFarm(),
      language: language,
    );
    await openTab(tester, texts(language).tabHerd);
    return data;
  }

  List<String> tags(WidgetTester tester) => [
    for (final row in tester.widgetList<AnimalRow>(find.byType(AnimalRow)))
      row.tag,
  ];

  Finder chip(String label) => find.descendant(
    of: find.byType(HerdFilters),
    matching: find.textContaining(label),
  );

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.ensureVisible(chip(label));
    await tester.pumpAndSettle();
    await tester.tap(chip(label));
    await tester.pumpAndSettle();
  }

  testWidgets('an animal opens before the list was ever shown', (tester) async {
    await pumpApp(tester, farm: await sampleFarm());
    GoRouter.of(tester.element(find.byType(AppBottomBar)))
        .go(Routes.animal('0412-f'));
    await tester.pumpAndSettle();
    expect(find.byType(AnimalScreen), findsOneWidget);
    await openTab(tester, l10n.tabHerd);
    expect(tags(tester), isNotEmpty);
  });

  testWidgets('shows the herd in the order of tags', (tester) async {
    final farm = FakeFarm(now: () => noon);
    for (final tag in ['1200', '77', '0412', '9']) {
      await farm.addAnimal(tag);
    }
    await pumpHerd(tester, farm: farm);
    expect(tags(tester), ['9', '77', '0412', '1200']);
  });

  for (final (language, rows) in [
    (
      'ru',
      [
        ('№ 0412 · Корова', '5 лет 2 мес · 512,5\u00a0кг'),
        (
          '№ 0508 · Бык',
          '3 года 9 мес · 780\u00a0кг (705–850\u00a0кг), по фото',
        ),
        ('№ 0413 · Корова', 'примерно 5 лет · вес не измерен'),
        ('№ 0733 · Телёнок', '9 мес · 186\u00a0кг'),
        ('№ 0120 · Овца', 'возраст не указан · вес не измерен'),
      ],
    ),
    (
      'kk',
      [
        ('№ 0412 · Сиыр', '5 жас 2 ай · 512,5\u00a0кг'),
        (
          '№ 0508 · Бұқа',
          '3 жас 9 ай · 780\u00a0кг (705–850\u00a0кг), фото бойынша',
        ),
        ('№ 0413 · Сиыр', 'шамамен 5 жас · салмағы өлшенбеген'),
        ('№ 0733 · Бұзау', '9 ай · 186\u00a0кг'),
        ('№ 0120 · Қой', 'жасы көрсетілмеген · салмағы өлшенбеген'),
      ],
    ),
  ]) {
    testWidgets('$language: a row has the group, the age and the weight', (
      tester,
    ) async {
      await pumpHerd(tester, language: language);
      for (final (title, details) in rows) {
        final row = find.ancestor(
          of: find.text(title),
          matching: find.byType(AnimalRow),
        );
        expect(
          find.descendant(of: row, matching: find.text(details)),
          findsOneWidget,
          reason: title,
        );
      }
    });
  }

  group('search', () {
    testWidgets('finds by a part of the tag', (tester) async {
      await pumpHerd(tester);
      await tester.enterText(find.byType(TextField), '07');
      await tester.pumpAndSettle();
      expect(tags(tester), ['0702', '0733']);
    });

    testWidgets('says when nothing is found and can be cleared', (
      tester,
    ) async {
      await pumpHerd(tester);
      expect(clear, findsNothing);
      await tester.enterText(find.byType(TextField), '999');
      await tester.pumpAndSettle();
      expect(find.text(l10n.herdNothing), findsOneWidget);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(find.byType(AnimalRow), findsWidgets);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '',
      );
    });
  });

  group('filters', () {
    testWidgets('have counts and leave out empty groups', (tester) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('1');
      await farm.addAnimal(
        '2',
        approx: true,
        weighed: scale('2026-12-25', 400),
      );
      await farm.addAnimal('3', species: Species.sheep);
      await pumpHerd(tester, farm: farm);
      expect(chip('${l10n.filterAll} 3'), findsOneWidget);
      expect(chip('${l10n.groupPlural('cow')} 2'), findsOneWidget);
      expect(chip('${l10n.groupPlural('sheep')} 1'), findsOneWidget);
      expect(chip('${l10n.filterWeigh} 2'), findsOneWidget);
      expect(chip('${l10n.filterApprox} 1'), findsOneWidget);
      expect(chip(l10n.groupPlural('bull')), findsNothing);
    });

    testWidgets('leave only the chosen animals', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpHerd(tester);
      await choose(tester, l10n.groupPlural('bull'));
      expect(tags(tester), ['0508', '0901']);
      expect(
        tester.getSemantics(chip(l10n.groupPlural('bull'))),
        isSemantics(isButton: true, isSelected: true),
      );
      await choose(tester, l10n.filterAll);
      expect(tags(tester).length, greaterThan(2));
      semantics.dispose();
    });

    testWidgets('work together with the search', (tester) async {
      await pumpHerd(tester);
      await choose(tester, l10n.filterWeigh);
      await tester.enterText(find.byType(TextField), '04');
      await tester.pumpAndSettle();
      expect(tags(tester), ['0413']);
    });

    testWidgets('a chosen group stays visible after its last animal is gone', (
      tester,
    ) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('1');
      final sheep = await farm.addAnimal('2', species: Species.sheep);
      await pumpHerd(tester, farm: farm);
      await choose(tester, l10n.groupPlural('sheep'));
      await farm.animals.delete(sheep);
      await tester.pumpAndSettle();
      expect(chip('${l10n.groupPlural('sheep')} 0'), findsOneWidget);
      expect(find.text(l10n.herdNothing), findsOneWidget);
    });

    testWidgets('the one chosen on «Сегодня» is scrolled into view', (
      tester,
    ) async {
      await pumpApp(tester, farm: await sampleFarm());
      final task = find.text(l10n.todayApprox(1));
      await tester.scrollUntilVisible(task, 100);
      await tester.ensureVisible(task);
      await tester.pumpAndSettle();
      await tester.tap(task);
      await tester.pumpAndSettle();
      final rect = tester.getRect(chip(l10n.filterApprox));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(iPhonePro.width));
    });
  });

  for (final (language, noTag, due) in [
    (
      'ru',
      ['Поставить бирку до 26.11.2026 · 1 мес · вес не измерен'],
      [
        'ноябрь 2026, месяц уже прошёл · 6 лет 11 мес · вес не измерен',
        'март 2027 · 6 лет 11 мес · вес не измерен',
      ],
    ),
    (
      'kk',
      ['Сырға тағу мерзімі: 26.11.2026 · 1 ай · салмағы өлшенбеген'],
      [
        'қараша 2026, ай өтіп кетті · 6 жас 11 ай · салмағы өлшенбеген',
        'наурыз 2027 · 6 жас 11 ай · салмағы өлшенбеген',
      ],
    ),
  ]) {
    testWidgets('$language: rows tell when a tag and a calf are expected', (
      tester,
    ) async {
      final l10n = texts(language);
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('0412', due: '2027-03-01');
      await farm.addAnimal('0500', due: '2026-11-01');
      await farm.addAnimal('0500/1', born: '2026-11-01', noTag: true);
      await farm.addAnimal('0600', weighed: scale('2026-12-25', 400));
      await pumpHerd(tester, farm: farm, language: language);
      expect(find.textContaining('${l10n.herdNoTag} · '), findsOneWidget);
      expect(find.text(l10n.markMany), findsNothing);

      List<String> details() => [
        for (final row in tester.widgetList<AnimalRow>(find.byType(AnimalRow)))
          row.details,
      ];
      await choose(tester, '${l10n.filterNoTag} 1');
      expect(details(), noTag);
      expect(find.text(l10n.markMany), findsNothing);
      await choose(tester, '${l10n.filterDue} 2');
      expect(tags(tester), ['0500', '0412']);
      expect(details(), due);
      expect(find.text(l10n.duePlan), findsOneWidget);
      expect(find.text(l10n.markMany), findsOneWidget);
      await tester.enterText(find.byType(TextField), '999');
      await tester.pumpAndSettle();
      expect(find.text(l10n.herdNothing), findsOneWidget);
    });
  }

  for (final (language, details) in [
    (
      'ru',
      [
        'Забито 24.12.2026 · 1 год 9 мес · вес не измерен',
        'Продано 20.12.2026 · 11 мес · 412\u00a0кг · Цена: 350\u00a0000\u00a0₸',
        'Продано 01.11.2025 · возраст не указан · вес не измерен',
      ],
    ),
    (
      'kk',
      [
        '24.12.2026 сойылды · 1 жас 9 ай · салмағы өлшенбеген',
        '20.12.2026 сатылды · 11 ай · 412\u00a0кг · Бағасы: 350\u00a0000\u00a0₸',
        '01.11.2025 сатылды · жасы көрсетілмеген · салмағы өлшенбеген',
      ],
    ),
  ]) {
    final l10n = texts(language);

    testWidgets('$language: those that left, the last one on top', (
      tester,
    ) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('0412');
      for (final (tag, born, date, reason, price, kg) in [
        ('9', null, '2025-11-01', LeftReason.sold, null, null),
        (
          '0508',
          '2025-03-01',
          '2026-12-24',
          LeftReason.slaughtered,
          null,
          null,
        ),
        ('0733', '2026-01-10', '2026-12-20', LeftReason.sold, 350000, 412.0),
      ]) {
        final id = await farm.addAnimal(tag, sex: Sex.male, born: born);
        await farm.animals.leave(
          id,
          date: day(date),
          reason: reason,
          salePrice: price,
          kg: kg,
        );
      }
      await pumpHerd(tester, farm: farm, language: language);
      expect(tags(tester), ['0412']);
      expect(chip('${l10n.filterAll} 1'), findsOneWidget);
      expect(find.text(l10n.movementTitle), findsNothing);

      await choose(tester, '${l10n.filterLeft} 3');
      expect(tags(tester), ['0508', '0733', '9']);
      expect([
        for (final row in tester.widgetList<AnimalRow>(find.byType(AnimalRow)))
          row.details,
      ], details);
      expect(find.text(l10n.movementTitle), findsOneWidget);
      expect(find.text(l10n.markMany), findsOneWidget);
      expect(find.text(l10n.duePlan), findsNothing);
      // The group is the one of the day on which it left.
      expect(find.text('№ 0733 · ${l10n.groupSingle('calf')}'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '07');
      await tester.pumpAndSettle();
      expect(tags(tester), ['0733']);
    });

    testWidgets('$language: everyone has left', (tester) async {
      final farm = FakeFarm(now: () => noon);
      final id = await farm.addAnimal('0412');
      await farm.animals.leave(
        id,
        date: day('2026-12-24'),
        reason: LeftReason.sold,
      );
      await pumpHerd(tester, farm: farm, language: language);
      // The herd is empty, but those that left can still be found.
      expect(find.text(l10n.emptyAddOne), findsOneWidget);
      await choose(tester, '${l10n.filterLeft} 1');
      expect(find.text(l10n.emptyAddOne), findsNothing);
      expect(tags(tester), ['0412']);
      await tester.tap(find.byType(AnimalRow));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.animalReturn));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.animalBackToHerd));
      await tester.pumpAndSettle();
      expect(find.text(l10n.herdNothing), findsOneWidget);
      await choose(tester, '${l10n.filterAll} 1');
      expect(tags(tester), ['0412']);
    });
  }

  testWidgets('an empty herd invites to add an animal', (tester) async {
    await pumpHerd(tester, farm: FakeFarm(now: () => noon));
    expect(find.text(l10n.emptyTitle), findsOneWidget);
    expect(find.text(l10n.emptyAddOne), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('a row opens the animal, and Back returns to the same place', (
    tester,
  ) async {
    final farm = FakeFarm(now: () => noon);
    await farm.animals.addBatch([
      for (var i = 100; i < 300; i++) sampleDraft('$i'),
    ]);
    await pumpHerd(tester, farm: farm);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    final row = tester.widget<AnimalRow>(find.byType(AnimalRow).at(3));
    final place = tester.getTopLeft(find.byWidget(row));

    await tester.tap(find.byWidget(row));
    await tester.pumpAndSettle();
    expect(tester.widget<AnimalScreen>(find.byType(AnimalScreen)).id, row.id);

    await tester.tap(find.text(l10n.animalBackToHerd));
    await tester.pumpAndSettle();
    expect(find.byType(HerdScreen), findsOneWidget);
    expect(
      tester.getTopLeft(
        find.byWidgetPredicate((w) => w is AnimalRow && w.id == row.id),
      ),
      place,
    );
  });

  testWidgets('draws only the visible part of a large herd', (tester) async {
    final farm = FakeFarm(now: () => noon);
    for (var from = 0; from < 1000; from += 250) {
      await farm.animals.addBatch([
        for (var i = from; i < from + 250; i++)
          sampleDraft('$i'.padLeft(4, '0')),
      ]);
    }
    await pumpHerd(tester, farm: farm);
    expect(
      find.byType(AnimalRow, skipOffstage: false).evaluate().length,
      lessThan(30),
    );
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -100000),
      100000,
    );
    await tester.pumpAndSettle();
    expect(find.text('№ 0999 · ${l10n.groupSingle('cow')}'), findsOneWidget);
  });
}
