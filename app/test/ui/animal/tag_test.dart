import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/animal/no_tag_card.dart';
import 'package:app/ui/animal/tag_screen.dart';
import 'package:app/ui/common/theme.dart';
import 'package:app/ui/shell/app_bottom_bar.dart';
import 'package:app/ui/shell/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

/// «Поставили бирку» and «Заменить бирку».
void main() {
  final l10n = texts('ru');

  /// A herd with a calf without a tag, opened at the card of [tag].
  Future<FakeFarm> openCard(
    WidgetTester tester, {
    String tag = '0412/1',
    String? born = '2026-12-15',
    String language = 'ru',
  }) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('0412', inzh: 'KZL112345678');
    await farm.addAnimal(
      '0412/1',
      born: born,
      noTag: true,
      mother: '0412',
      weighed: scale('2026-12-15', 31.5),
    );
    await pumpApp(tester, farm: farm, language: language);
    await openTab(tester, texts(language).tabHerd);
    await press(tester, find.textContaining('№ $tag · '));
    expect(find.byType(AnimalScreen), findsOneWidget);
    return farm;
  }

  for (final language in ['ru', 'kk']) {
    final l10n = texts(language);

    group(language, () {
      testWidgets('a calf gets its tag and keeps everything else', (
        tester,
      ) async {
        final farm = await openCard(tester, language: language);
        final before = await farm.animal('0412/1');
        expect(find.text(l10n.animalNoTag), findsOneWidget);
        expect(find.text(l10n.animalTagDue('11.01.2027')), findsOneWidget);
        expect(find.text(l10n.tagReplace), findsNothing);
        await pressText(tester, l10n.tagPlaced);
        // Today is the date of registration unless told otherwise.
        expect(find.text('25.12.2026'), findsOneWidget);
        await type(tester, l10n.fieldNewTag, ' 0801 ');
        await type(tester, l10n.fieldInzh, 'kzl1 1234 5679');
        await pressText(tester, l10n.save);

        final calf = await farm.animal('0801');
        expect(calf.id, before.id);
        expect(calf.tagTemp, isFalse);
        // The number was never on a tag.
        expect(calf.oldTags, isEmpty);
        expect(calf.inzh, 'KZL112345679');
        expect(calf.registeredDate, day('2026-12-25'));
        expect((calf.motherTag, calf.birthDate), ('0412', day('2026-12-15')));
        expect((await farm.history('0801')).single.kg, 31.5);

        expect(find.byType(TagScreen), findsNothing);
        expect(find.text(l10n.doneTag('0801')), findsWidgets);
        expect(find.text(l10n.weightHistory), findsOneWidget);
        expect(find.text('${l10n.fieldInzh}: KZL112345679'), findsOneWidget);
        expect(
          find.text('${l10n.fieldRegisteredDate}: 25.12.2026'),
          findsOneWidget,
        );
        await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
        await tester.pumpAndSettle();
        expect(find.text(l10n.animalTitle('0801')), findsOneWidget);
        expect(find.byType(NoTagCard), findsNothing);
      });

      testWidgets('a lost tag is replaced and stays in the history', (
        tester,
      ) async {
        final farm = await openCard(tester, tag: '0412', language: language);
        expect(find.text(l10n.tagPlaced), findsNothing);
        await pressText(tester, l10n.tagReplace);
        // Neither changes together with the tag.
        expect(field(l10n.fieldInzh), findsNothing);
        expect(find.text(l10n.fieldRegisteredDate), findsNothing);
        await type(tester, l10n.fieldNewTag, '0999');
        await pressText(tester, l10n.save);

        final cow = await farm.animal('0999');
        expect(cow.oldTags, ['0412']);
        expect((cow.inzh, cow.registeredDate), ('KZL112345678', null));
        expect(find.text(l10n.animalOldTags('0412')), findsOneWidget);
        // She is still found by the old one.
        await openTab(tester, l10n.tabHerd);
        await type(tester, l10n.herdSearch, '0412');
        expect(find.textContaining('№ 0999 · '), findsOneWidget);
      });

      testWidgets('mistakes are shown', (tester) async {
        final farm = await openCard(tester, language: language);
        await pressText(tester, l10n.tagPlaced);
        for (final (tag, inzh, errors) in [
          ('', 'KZL', [l10n.errorTagEmpty, l10n.errorInzh]),
          ('0412', '', [l10n.errorTagTaken('0412')]),
          ('0801', 'KZL112345678', [l10n.errorInzhTaken('0412')]),
        ]) {
          await type(tester, l10n.fieldNewTag, tag);
          await type(tester, l10n.fieldInzh, inzh);
          for (final error in errors) {
            expect(find.text(error), findsNothing);
          }
          await pressText(tester, l10n.save);
          for (final error in errors) {
            expect(find.text(error), findsOneWidget);
          }
          expect((await farm.animal('0412/1')).tagTemp, isTrue);
        }
      });
    });
  }

  testWidgets('a number of an animal that has left is taken too', (
    tester,
  ) async {
    final farm = FakeFarm(now: () => noon);
    final sold = await farm.addAnimal('0300', inzh: 'KZL112345678');
    await farm.animals.leave(
      sold,
      date: day('2026-11-20'),
      reason: LeftReason.sold,
    );
    final calf = await farm.addAnimal('0412/1', noTag: true);
    await pumpApp(tester, farm: farm);
    // Neither «Добавить» nor the form for changes was open before.
    GoRouter.of(tester.element(find.byType(AppBottomBar)))
        .go(Routes.animal(calf));
    await tester.pumpAndSettle();
    await pressText(tester, l10n.tagPlaced);
    await type(tester, l10n.fieldNewTag, '0801');
    await type(tester, l10n.fieldInzh, 'KZL112345678');
    await pressText(tester, l10n.save);
    expect(find.text(l10n.errorInzhTaken('0300')), findsOneWidget);
    expect((await farm.animal('0412/1')).tagTemp, isTrue);
  });

  testWidgets('the date of registration can be left out', (tester) async {
    final farm = await openCard(tester);
    await pressText(tester, l10n.tagPlaced);
    await press(tester, find.byTooltip('Удалить текст'));
    await type(tester, l10n.fieldNewTag, '0801');
    await pressText(tester, l10n.save);
    final calf = await farm.animal('0801');
    expect((calf.registeredDate, calf.inzh), (null, null));
  });

  testWidgets('a deadline that has passed is red', (tester) async {
    await openCard(tester, born: '2026-11-01');
    final late = tester.widget<Text>(
      find.text('Поставить бирку до 26.11.2026'),
    );
    expect(late.style!.color, AppColors.danger);
  });

  testWidgets('without a date of birth there is no deadline', (tester) async {
    await openCard(tester, born: null);
    expect(find.text(l10n.animalNoTag), findsOneWidget);
    expect(find.textContaining('Поставить бирку до'), findsNothing);
  });

  testWidgets('an animal with a wrong date of birth can get a tag', (
    tester,
  ) async {
    // From a phone with a wrong clock.
    final farm = await openCard(tester, born: '2027-02-01');
    await pressText(tester, l10n.tagPlaced);
    await press(tester, find.byIcon(Icons.calendar_today_outlined));
    await tester.tap(find.text('ОК'));
    await tester.pumpAndSettle();
    await type(tester, l10n.fieldNewTag, '0801');
    await pressText(tester, l10n.save);
    expect((await farm.animal('0801')).registeredDate, day('2026-12-25'));
  });

  testWidgets('«Отмена» changes nothing', (tester) async {
    final farm = await openCard(tester);
    await pressText(tester, l10n.tagPlaced);
    await type(tester, l10n.fieldNewTag, '0801');
    await pressText(tester, l10n.cancel);
    expect(find.byType(AnimalScreen), findsOneWidget);
    expect((await farm.animal('0412/1')).tagTemp, isTrue);
  });

  testWidgets('an animal that has left the herd gets no tag', (tester) async {
    final farm = await openCard(tester);
    await farm.animals.leave(
      '0412/1-f',
      date: day('2026-12-24'),
      reason: LeftReason.sold,
    );
    await tester.pumpAndSettle();
    expect(find.byType(AnimalScreen), findsOneWidget);
    expect(find.text(l10n.tagPlaced), findsNothing);
    expect(find.text(l10n.tagReplace), findsNothing);
  });

  testWidgets('from the first day to the tag nothing is lost', (tester) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('0412', due: '2026-12-01');
    await pumpApp(tester, farm: farm);
    await openTab(tester, l10n.tabAdd);
    await pressText(tester, l10n.fieldTagTemp);
    await type(tester, l10n.fieldMother, '0412');
    await type(tester, l10n.fieldFirstWeight, '31,5');
    await pressText(tester, l10n.save);

    // Not on the first days: the tag is put on after a week.
    await openTab(tester, l10n.tabToday);
    expect(find.text(l10n.todayTags(1)), findsNothing);
    await tester.pump(const Duration(days: 6));
    await tester.pumpAndSettle();
    expect(find.text(l10n.todayTags(1)), findsNothing);
    await tester.pump(const Duration(days: 1));
    await tester.pumpAndSettle();
    expect(find.text(l10n.todayTags(1)), findsOneWidget);
    expect(find.text(l10n.todayTagsSoon('21.01.2027')), findsOneWidget);

    await pressText(tester, l10n.todayTags(1));
    await press(tester, find.textContaining('№ 0412/1 · '));
    await pressText(tester, l10n.tagPlaced);
    await type(tester, l10n.fieldNewTag, '0801');
    await pressText(tester, l10n.save);
    expect((await farm.history('0801')).single.kg, 31.5);
    await openTab(tester, l10n.tabToday);
    expect(find.text(l10n.todayTags(1)), findsNothing);
  });
}
