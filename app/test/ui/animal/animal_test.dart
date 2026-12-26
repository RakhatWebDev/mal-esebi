import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/animal_access.dart';
import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/animal/weight_chart.dart';
import 'package:app/ui/herd/herd_screen.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  final l10n = texts('ru');

  /// Opens the card of [tag] from the herd list.
  Future<void> openCard(
    WidgetTester tester,
    FakeFarm farm,
    String tag, {
    String language = 'ru',
  }) async {
    await pumpApp(tester, farm: farm, language: language);
    await openTab(tester, texts(language).tabHerd);
    await press(tester, find.textContaining('№ $tag · '));
    expect(find.byType(AnimalScreen), findsOneWidget);
  }

  Future<FakeFarm> cow({
    List<(String, double)> weights = const [],
    String? born = '2021-10-20',
    bool approx = false,
  }) async {
    final farm = FakeFarm(now: () => noon);
    final id = await farm.addAnimal('0412', born: born, approx: approx);
    for (final (date, kg) in weights) {
      await farm.weighings.add(id, scale(date, kg));
    }
    return farm;
  }

  group('shows', () {
    testWidgets('who it is', (tester) async {
      final farm = await cow();
      final animal = await farm.animal('0412');
      await farm.animals.edit(
        from: animal,
        to: animal.copyWith(motherTag: '0077'),
      );
      await openCard(tester, farm, '0412');
      expect(find.text('№ 0412'), findsOneWidget);
      expect(find.text('Корова'), findsOneWidget);
      expect(find.text('казахская белоголовая'), findsOneWidget);
      expect(find.text('Мать: № 0077'), findsOneWidget);
      expect(find.text('5 лет 2 мес'), findsOneWidget);
      expect(find.text('Дата рождения 20.10.2021'), findsOneWidget);
      expect(find.text('не измерен'), findsOneWidget);
      expect(find.text(l10n.weightHistory), findsNothing);
    });

    testWidgets('the sex of a calf, which its group does not tell', (
      tester,
    ) async {
      await openCard(tester, await cow(born: '2026-06-01'), '0412');
      expect(find.text('Телёнок · Самка'), findsOneWidget);
    });

    testWidgets('a sheep without the breed of cattle', (tester) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('0120', species: Species.sheep, born: null);
      await openCard(tester, farm, '0120');
      expect(find.text(l10n.breedDefault), findsNothing);
      expect(find.text('не указан'), findsOneWidget);
      expect(find.text(l10n.bornUnknown), findsOneWidget);
    });

    testWidgets('that the age is approximate', (tester) async {
      await openCard(
        tester,
        await cow(born: '2021-12-25', approx: true),
        '0412',
      );
      expect(find.text('примерно 5 лет'), findsOneWidget);
      expect(find.text(l10n.bornApprox), findsOneWidget);
    });

    testWidgets('the last weight, the gain and the history', (tester) async {
      await openCard(
        tester,
        await cow(weights: [('2026-11-01', 497.5), ('2026-12-01', 512.5)]),
        '0412',
      );
      expect(find.text('512,5\u00a0кг'), findsNWidgets(2));
      expect(find.text('с весов, 01.12.2026'), findsNWidgets(2));
      expect(find.text('+15 кг за 30 дн. · 0,5 кг в день'), findsOneWidget);
      expect(find.text(l10n.weightHistory), findsOneWidget);
      expect(find.text('497,5\u00a0кг'), findsOneWidget);
      // The ends of the line on the chart.
      expect(find.text('497,5\u00a0кг\nс весов, 01.11.2026'), findsOneWidget);
      expect(find.text('512,5\u00a0кг\nс весов, 01.12.2026'), findsOneWidget);
    });

    testWidgets('a loss of weight with a minus', (tester) async {
      await openCard(
        tester,
        await cow(weights: [('2026-11-01', 1010), ('2026-12-01', 1000)]),
        '0412',
      );
      expect(find.textContaining('−10 кг за 30 дн.'), findsOneWidget);
      expect(find.textContaining('−0,3 кг в день'), findsOneWidget);
    });

    testWidgets('no chart for weighings of one day', (tester) async {
      await openCard(
        tester,
        await cow(weights: [('2026-12-01', 500), ('2026-12-01', 512)]),
        '0412',
      );
      expect(find.byType(WeightChart), findsNothing);
    });

    testWidgets('the range of a weight by photo', (tester) async {
      final farm = await cow();
      await farm.weighings.add(
        (await farm.animal('0412')).id,
        WeighingDraft(
          date: day('2026-12-01'),
          kg: 410,
          kgLow: 370,
          kgHigh: 450,
          source: WeighingSource.photo,
        ),
      );
      await openCard(tester, farm, '0412');
      expect(find.text('370–450\u00a0кг'), findsNWidgets(2));
      expect(find.text('по фото, 01.12.2026'), findsNWidgets(2));
    });

    testWidgets('the weight and the date of a touched point', (tester) async {
      await openCard(
        tester,
        await cow(
          weights: [
            ('2026-10-01', 480),
            ('2026-11-01', 497.5),
            ('2026-12-01', 512.5),
          ],
        ),
        '0412',
      );
      final data = tester.widget<LineChart>(find.byType(LineChart)).data;
      final line = data.lineBarsData.single;
      expect(
        data.lineTouchData.touchTooltipData
            .getTooltipItems([LineBarSpot(line, 0, line.spots[1])])
            .single!
            .text,
        '497,5\u00a0кг\nс весов, 01.11.2026',
      );
    });

    testWidgets('that there is no such animal', (tester) async {
      await pumpApp(tester);
      await openTab(tester, l10n.tabHerd);
      GoRouter.of(tester.element(find.byType(HerdScreen))).go('/herd/a');
      await tester.pumpAndSettle();
      expect(find.text(l10n.herdNothing), findsOneWidget);
      await pressText(tester, l10n.animalBackToHerd);
      expect(find.byType(HerdScreen), findsOneWidget);
    });
  });

  group('a weighing', () {
    testWidgets('is added', (tester) async {
      final farm = await cow();
      await openCard(tester, farm, '0412');
      expect(find.text('25.12.2026'), findsOneWidget);
      await type(tester, l10n.fieldKg, '512.5');
      await pressText(tester, l10n.weighSave);
      final saved = (await farm.history('0412')).single;
      expect(saved.kg, 512.5);
      expect(saved.date, day('2026-12-25'));
      expect(find.text(l10n.doneWeighed('0412', '512,5')), findsOneWidget);
      expect(fieldText(tester, l10n.fieldKg), '');
    });

    testWidgets('has a date that a screen reader can say', (tester) async {
      final semantics = tester.ensureSemantics();
      await openCard(tester, await cow(), '0412');
      expect(
        tester.getSemantics(find.text('25.12.2026')),
        isSemantics(label: '${l10n.fieldDate}\n25.12.2026', isButton: true),
      );
      semantics.dispose();
    });

    testWidgets('can be of an earlier day', (tester) async {
      final farm = await cow();
      await openCard(tester, farm, '0412');
      await type(tester, l10n.fieldKg, '500');
      await press(tester, find.byIcon(Icons.calendar_today_outlined));
      await tester.tap(find.text('20'));
      await tester.tap(find.text('ОК'));
      await tester.pumpAndSettle();
      await pressText(tester, l10n.weighSave);
      expect((await farm.history('0412')).single.date, day('2026-12-20'));
    });

    for (final kg in ['', '0', '1500']) {
      testWidgets('of «$kg» kg is refused', (tester) async {
        final farm = await cow();
        await openCard(tester, farm, '0412');
        await type(tester, l10n.fieldKg, kg);
        await pressText(tester, l10n.weighSave);
        expect(find.text(l10n.errorKg), findsOneWidget);
        expect(await farm.history('0412'), isEmpty);
        await type(tester, l10n.fieldKg, '5');
        expect(find.text(l10n.errorKg), findsNothing);
      });
    }

    testWidgets('is deleted after a question', (tester) async {
      final farm = await cow(
        weights: [('2026-11-01', 497.5), ('2026-12-01', 512.5)],
      );
      await openCard(tester, farm, '0412');
      final delete = find.text(l10n.weightDelete).first;
      await press(tester, delete);
      expect(find.text(l10n.deleteConfirm), findsOneWidget);
      await tester.tap(find.text(l10n.cancel));
      await tester.pumpAndSettle();
      expect(await farm.history('0412'), hasLength(2));

      await press(tester, delete);
      await tester.tap(find.widgetWithText(FilledButton, l10n.weightDelete));
      await tester.pumpAndSettle();
      expect((await farm.history('0412')).single.kg, 497.5);
      expect(find.text(l10n.doneDeleted), findsOneWidget);
    });
  });

  group('deleting the animal', () {
    testWidgets('asks first and returns to the herd', (tester) async {
      final farm = await sampleFarm();
      final before = (await farm.herd).length;
      await openCard(tester, farm, '0412');
      await pressText(tester, l10n.animalDelete);
      expect(find.text(l10n.deleteConfirm), findsOneWidget);
      await tester.tap(find.text(l10n.cancel));
      await tester.pumpAndSettle();
      expect(await farm.herd, hasLength(before));

      await pressText(tester, l10n.animalDelete);
      await tester.tap(find.widgetWithText(FilledButton, l10n.animalDelete));
      await tester.pumpAndSettle();
      expect(await farm.herd, hasLength(before - 1));
      expect(await farm.animals.findByTag('0412'), isNull);
      expect(find.byType(HerdScreen), findsOneWidget);
      expect(find.text(l10n.doneDeleted), findsOneWidget);
    });

    FarmMember member(String id, MemberRole role) =>
        FarmMember(farmId: 'f', userId: id, role: role, createdAt: noon);

    for (final (me, allowed) in [('o', true), ('w', false), (null, false)]) {
      testWidgets('on a shared farm for user $me: $allowed', (tester) async {
        final farm = await cow();
        farm.members = [
          member('o', MemberRole.owner),
          member('w', MemberRole.worker),
        ];
        final container = ProviderContainer(
          overrides: [
            ...farm.overrides,
            currentUserIdProvider.overrideWithValue(me),
          ],
        );
        addTearDown(container.dispose);
        container.listen(canDeleteAnimalsProvider, (_, _) {});
        await tester.pump();
        expect(container.read(canDeleteAnimalsProvider), allowed);
      });
    }

    testWidgets('has no button for a worker', (tester) async {
      final farm = await cow();
      farm.members = [member('o', MemberRole.owner)];
      await openCard(tester, farm, '0412');
      expect(find.text(l10n.animalDelete), findsNothing);
      expect(find.text(l10n.animalEdit), findsOneWidget);
    });
  });
}
