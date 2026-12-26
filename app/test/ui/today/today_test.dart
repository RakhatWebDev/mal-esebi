import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/services/sync_service.dart';
import 'package:app/domain/examples.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/add/add_screen.dart';
import 'package:app/ui/common/animal_row.dart';
import 'package:app/ui/common/task_card.dart';
import 'package:app/ui/hay/hay_screen.dart';
import 'package:app/ui/herd/herd_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  final l10n = texts('ru');

  Future<void> press(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Set<String> tagsInList(WidgetTester tester) => {
    for (final row in tester.widgetList<AnimalRow>(find.byType(AnimalRow)))
      row.tag,
  };

  TaskTone toneOf(WidgetTester tester, String title) => tester
      .widget<TaskCard>(
        find.ancestor(of: find.text(title), matching: find.byType(TaskCard)),
      )
      .tone;

  group('the date', () {
    for (final (language, before, after) in [
      ('ru', 'Пятница, 25 декабря', 'Суббота, 26 декабря'),
      ('kk', 'Жұма, 25 желтоқсан', 'Сенбі, 26 желтоқсан'),
    ]) {
      testWidgets('$language: changes at midnight', (tester) async {
        await pumpApp(tester, language: language);
        expect(find.text(before), findsOneWidget);
        await tester.pump(const Duration(hours: 11, minutes: 59));
        expect(find.text(before), findsOneWidget);
        await tester.pump(const Duration(minutes: 1));
        await tester.pump();
        expect(find.text(after), findsOneWidget);
      });
    }
  });

  group('an empty herd', () {
    testWidgets('invites to add an animal', (tester) async {
      await pumpApp(tester);
      expect(find.text(l10n.emptyTitle), findsOneWidget);
      expect(find.byType(TaskCard), findsNothing);
      await press(tester, l10n.emptyAddOne);
      expect(tester.widget<AddScreen>(find.byType(AddScreen)).many, isFalse);
    });

    testWidgets('invites to add a whole group', (tester) async {
      await pumpApp(tester);
      await press(tester, l10n.emptyAddMany);
      expect(tester.widget<AddScreen>(find.byType(AddScreen)).many, isTrue);
    });

    testWidgets('shows examples, also after a double tap', (tester) async {
      final farm = await pumpApp(tester);
      await tester.tap(find.text(l10n.emptyAddExamples));
      await tester.tap(find.text(l10n.emptyAddExamples));
      await tester.pumpAndSettle();
      final herd = (await tester.runAsync(
        () => farm.animals.watchHerd().first,
      ))!;
      expect(
        {for (final animal in herd) animal.tag: animal.lastWeighing?.kg},
        {
          for (final example in exampleHerd(day('2026-12-25')))
            example.animal.tag: example.weighings.lastOrNull?.kg,
        },
      );
      expect(find.text(l10n.todayExamples(herd.length)), findsOneWidget);
    });
  });

  testWidgets('counts heads by group and leaves out empty groups', (
    tester,
  ) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('1');
    await farm.addAnimal('2');
    await farm.addAnimal('3', species: Species.sheep);
    await pumpApp(tester, farm: farm);

    // A screen reader reads the name together with the number.
    final semantics = tester.ensureSemantics();
    for (final (name, count) in [
      (l10n.todayTotal, 3),
      (l10n.groupPlural('cow'), 2),
      (l10n.groupPlural('sheep'), 1),
    ]) {
      expect(find.bySemanticsLabel('$name\n$count'), findsOneWidget);
    }
    expect(find.text(l10n.groupPlural('bull')), findsNothing);
    semantics.dispose();
  });

  group('tasks', () {
    testWidgets('«Пора взвесить» opens the animals without a fresh weight', (
      tester,
    ) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('1');
      await farm.addAnimal('2', weighed: scale('2026-11-24', 400));
      await farm.addAnimal('3', weighed: scale('2026-11-25', 400));
      await pumpApp(tester, farm: farm);
      await press(tester, l10n.todayWeigh(2));
      expect(find.byType(HerdScreen), findsOneWidget);
      expect(tagsInList(tester), {'1', '2'});
    });

    testWidgets('«Возраст примерно» opens such animals', (tester) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('1');
      await farm.addAnimal('2', approx: true);
      await pumpApp(tester, farm: farm);
      await press(tester, l10n.todayApprox(1));
      expect(tagsInList(tester), {'2'});
    });

    for (final language in ['ru', 'kk']) {
      final l10n = texts(language);

      testWidgets('$language: «Пора ставить бирки» opens those without a tag', (
        tester,
      ) async {
        final farm = FakeFarm(now: () => noon);
        await farm.addAnimal('1');
        await farm.addAnimal('1/1', born: '2026-12-15', noTag: true);
        await farm.addAnimal('2/1', born: '2026-12-24', noTag: true);
        await pumpApp(tester, farm: farm, language: language);
        final title = l10n.todayTags(1);
        expect(toneOf(tester, title), TaskTone.normal);
        expect(find.text(l10n.todayTagsSoon('11.01.2027')), findsOneWidget);

        await farm.addAnimal('3/1', born: '2026-11-01', noTag: true);
        await tester.pumpAndSettle();
        expect(toneOf(tester, l10n.todayTags(2)), TaskTone.warning);
        expect(find.text(l10n.todayTagsLate(1)), findsOneWidget);
        await press(tester, l10n.todayTags(2));
        expect(tagsInList(tester), {'1/1', '2/1', '3/1'});
      });

      testWidgets(
        '$language: «Отёл в этом месяце» opens all who are expected',
        (tester) async {
          final farm = FakeFarm(now: () => noon);
          await farm.addAnimal('1', due: '2026-12-01');
          await farm.addAnimal('2', due: '2027-03-01');
          await farm.addAnimal('3');
          await pumpApp(tester, farm: farm, language: language);
          expect(find.text('${l10n.filterDue}: 2'), findsOneWidget);
          await press(tester, l10n.todayDue(1));
          expect(tagsInList(tester), {'1', '2'});
        },
      );
    }

    testWidgets('a tag is needed also when the age is unknown', (tester) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('1/1', born: null, noTag: true);
      await pumpApp(tester, farm: farm);
      expect(find.text(l10n.todayTags(1)), findsOneWidget);
      expect(find.text(l10n.animalNoTag), findsOneWidget);
    });

    testWidgets('one tag on two animals opens both', (tester) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('1');
      await farm.addSameTag('0901');
      await pumpApp(tester, farm: farm);
      final title = l10n.todayTagConflict('0901');
      expect(toneOf(tester, title), TaskTone.warning);
      await press(tester, title);
      expect(find.byType(AnimalRow), findsNWidgets(2));
      expect(tagsInList(tester), {'0901'});
    });

    testWidgets('are gone when there is nothing to do', (tester) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('1', weighed: scale('2026-12-25', 400));
      await pumpApp(tester, farm: farm);
      // The hay card stays: it is also the way to the calculation.
      expect(find.byType(TaskCard), findsOneWidget);
    });

    testWidgets('an opened list starts from its top', (tester) async {
      final farm = FakeFarm(now: () => noon);
      await farm.animals.addBatch([
        for (var i = 100; i < 200; i++) sampleDraft('$i'),
      ]);
      await pumpApp(tester, farm: farm);
      await openTab(tester, l10n.tabHerd);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pumpAndSettle();
      await openTab(tester, l10n.tabToday);
      await press(tester, l10n.todayWeigh(100));
      expect(find.text(l10n.herdSearch).hitTestable(), findsOneWidget);
      expect(tester.widget<AnimalRow>(find.byType(AnimalRow).first).tag, '100');
    });

    testWidgets('an opened list forgets the search left in it', (tester) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('1');
      await farm.addAnimal('2');
      await farm.addSameTag('0901');
      await pumpApp(tester, farm: farm);
      await press(tester, l10n.todayTagConflict('0901'));
      await openTab(tester, l10n.tabToday);
      await press(tester, l10n.todayWeigh(4));
      expect(tagsInList(tester), {'1', '2', '0901'});
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '',
      );
    });
  });

  group('hay', () {
    // A cow eats 10 kg a day, so 100 cows eat a tonne.
    Future<FakeFarm> cows() async {
      final farm = FakeFarm(now: () => noon);
      await farm.animals.addBatch([
        for (var i = 0; i < 100; i++) sampleDraft('$i'),
      ]);
      return farm;
    }

    testWidgets('without a stock asks for it', (tester) async {
      await pumpApp(tester, farm: await cows());
      expect(toneOf(tester, l10n.todayHayNoStock), TaskTone.warning);
      expect(find.text(l10n.todayHayDaily('1')), findsOneWidget);
      await press(tester, l10n.todayHayNoStock);
      expect(find.byType(HayScreen), findsOneWidget);
    });

    testWidgets('warns when it is not enough', (tester) async {
      final farm = await cows();
      await farm.hay.setStock(99.5);
      await pumpApp(tester, farm: farm);
      expect(toneOf(tester, l10n.todayHayLasts('99')), TaskTone.warning);
      expect(find.text(l10n.todayHayShort('180', '81')), findsOneWidget);
    });

    testWidgets('is calm when it is enough', (tester) async {
      final farm = await cows();
      await farm.hay.setStock(1500);
      await pumpApp(tester, farm: farm);
      expect(toneOf(tester, l10n.todayHayLasts('1\u00a0500')), TaskTone.normal);
      expect(find.text(l10n.todayHayEnough('180')), findsOneWidget);
    });

    testWidgets('of a small herd is not rounded to nothing', (tester) async {
      final farm = FakeFarm(now: () => noon);
      for (final tag in ['1', '2', '3']) {
        await farm.addAnimal(tag);
      }
      await pumpApp(tester, farm: farm);
      expect(find.text(l10n.todayHayDaily('0,03')), findsOneWidget);
      await farm.hay.setStock(5);
      await tester.pumpAndSettle();
      expect(find.text(l10n.todayHayShort('180', '0,4')), findsOneWidget);
    });

    testWidgets('eaten by nobody is enough for any time', (tester) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('1');
      await farm.hay.setNorm(AnimalGroup.cow, 0);
      await farm.hay.setStock(5);
      await pumpApp(tester, farm: farm);
      expect(find.text(l10n.todayHayDaily('0')), findsOneWidget);
      expect(find.text(l10n.todayHayEnough('180')), findsOneWidget);
    });
  });

  group('changes that wait for the network', () {
    testWidgets('are counted', (tester) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('1');
      farm.sync.status = const SyncStatus(phase: SyncPhase.offline, pending: 3);
      await pumpApp(tester, farm: farm);
      expect(toneOf(tester, l10n.todayPending(3)), TaskTone.quiet);
    });

    for (final phase in [SyncPhase.localOnly, SyncPhase.removed]) {
      testWidgets('are not promised to be sent when ${phase.name}', (
        tester,
      ) async {
        final farm = FakeFarm(now: () => noon);
        await farm.addAnimal('1');
        farm.sync.status = SyncStatus(phase: phase, pending: 3);
        await pumpApp(tester, farm: farm);
        expect(find.text(l10n.todayTotal), findsOneWidget);
        expect(find.text(l10n.todayPending(3)), findsNothing);
      });
    }
  });

  group('examples', () {
    Future<void> pump(WidgetTester tester) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('1');
      await farm.addAnimal('2', example: true);
      await farm.addAnimal('3', example: true);
      await pumpApp(tester, farm: farm);
      expect(find.text(l10n.todayExamples(2)), findsOneWidget);
      await press(tester, l10n.todayExamplesDelete);
      expect(find.text(l10n.deleteConfirm), findsOneWidget);
    }

    testWidgets('are deleted after a confirmation', (tester) async {
      await pump(tester);
      await tester.tap(find.text(l10n.todayExamplesDelete).last);
      await tester.pumpAndSettle();
      expect(find.text(l10n.todayExamples(2)), findsNothing);
      expect(find.text(l10n.doneDeleted), findsOneWidget);
      await openTab(tester, l10n.tabHerd);
      expect(tagsInList(tester), {'1'});
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });

    testWidgets('stay when the person changes their mind', (tester) async {
      await pump(tester);
      await tester.tap(find.text(l10n.cancel));
      await tester.pumpAndSettle();
      expect(find.text(l10n.todayExamples(2)), findsOneWidget);
    });
  });
}
