import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/animal/date_field.dart';
import 'package:app/ui/animal/edit_animal_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  final l10n = texts('ru');
  late FakeFarm farm;

  Future<void> openEdit(
    WidgetTester tester, {
    String? born = '2021-10-20',
    bool approx = false,
  }) async {
    farm = FakeFarm(now: () => noon);
    await farm.addAnimal('0412', born: born, approx: approx);
    await farm.addAnimal('0500');
    await pumpApp(tester, farm: farm);
    await openTab(tester, l10n.tabHerd);
    await press(tester, find.textContaining('№ 0412 · '));
    await pressText(tester, l10n.animalEdit);
    expect(find.byType(EditAnimalScreen), findsOneWidget);
  }

  testWidgets('changes every field', (tester) async {
    await openEdit(tester);
    expect(fieldText(tester, l10n.fieldTag), '0412');
    expect(find.text('20.10.2021'), findsOneWidget);
    await type(tester, l10n.fieldTag, '0413');
    await pressText(tester, l10n.species('sheep'));
    await pressText(tester, l10n.sex('m'));
    await type(tester, l10n.fieldMother, '0077');
    await press(tester, find.byTooltip('Удалить текст'));
    await press(tester, bornToday);
    await pressText(tester, l10n.save);

    final saved = await farm.animal('0413');
    expect(saved.species, Species.sheep);
    expect(saved.sex, Sex.male);
    expect(saved.motherTag, '0077');
    expect(saved.birthDate, day('2026-12-25'));
    expect(find.byType(EditAnimalScreen), findsNothing);
    expect(find.byType(AnimalScreen), findsOneWidget);
    expect(find.text(l10n.doneSaved), findsWidgets);
  });

  testWidgets('has no field for a weight', (tester) async {
    await openEdit(tester);
    expect(field(l10n.fieldFirstWeight), findsNothing);
  });

  testWidgets('an approximate date does not move when the tag is changed', (
    tester,
  ) async {
    await openEdit(tester, born: '2021-10-07', approx: true);
    expect(fieldText(tester, l10n.fieldYears), '5');
    expect(fieldText(tester, l10n.fieldMonths), '2');
    await type(tester, l10n.fieldTag, '0413');
    await pressText(tester, l10n.save);
    final saved = await farm.animal('0413');
    expect(saved.birthDate, day('2021-10-07'));
    expect(saved.birthApprox, isTrue);
  });

  testWidgets('an approximate age is replaced with a date', (tester) async {
    await openEdit(tester, born: '2021-10-07', approx: true);
    await pressText(tester, l10n.ageByDate);
    await press(tester, bornToday);
    await pressText(tester, l10n.save);
    final saved = await farm.animal('0412');
    expect(saved.birthDate, day('2026-12-25'));
    expect(saved.birthApprox, isFalse);
  });

  for (final (approx, other) in [
    (true, l10n.ageByDate),
    (false, l10n.ageByHand),
  ]) {
    testWidgets('looking at «$other» does not erase the age', (tester) async {
      await openEdit(tester, approx: approx);
      await pressText(tester, other);
      await pressText(tester, l10n.save);
      final saved = await farm.animal('0412');
      expect(saved.birthDate, day('2021-10-20'));
      expect(saved.birthApprox, approx);
    });
  }

  testWidgets('a wrong age can be erased', (tester) async {
    await openEdit(tester, approx: true);
    await type(tester, l10n.fieldYears, '');
    await type(tester, l10n.fieldMonths, '');
    await pressText(tester, l10n.save);
    final saved = await farm.animal('0412');
    expect(saved.birthDate, isNull);
    expect(saved.birthApprox, isFalse);
  });

  testWidgets('a wrong date can be erased', (tester) async {
    await openEdit(tester);
    await press(tester, find.byTooltip('Удалить текст'));
    expect(find.text('20.10.2021'), findsNothing);
    await pressText(tester, l10n.save);
    expect((await farm.animal('0412')).birthDate, isNull);
  });

  testWidgets('a mother can be removed', (tester) async {
    await openEdit(tester);
    await type(tester, l10n.fieldMother, '0077');
    await pressText(tester, l10n.save);
    // The message about the first change covers the bottom of the screen.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await pressText(tester, l10n.animalEdit);
    await type(tester, l10n.fieldMother, ' ');
    await pressText(tester, l10n.save);
    expect((await farm.animal('0412')).motherTag, isNull);
  });

  for (final (tag, error) in [
    ('', l10n.errorTagEmpty),
    ('0500', l10n.errorTagTaken('0500')),
  ]) {
    testWidgets('error: tag «$tag»', (tester) async {
      await openEdit(tester);
      await type(tester, l10n.fieldTag, tag);
      await pressText(tester, l10n.save);
      expect(find.text(error), findsOneWidget);
      expect(find.byType(EditAnimalScreen), findsOneWidget);
      expect(await farm.animals.findByTag('0412'), isNotNull);
    });
  }

  testWidgets('error: a wrong age', (tester) async {
    await openEdit(tester);
    await pressText(tester, l10n.ageByHand);
    await type(tester, l10n.fieldYears, '2020');
    await pressText(tester, l10n.save);
    expect(find.text(l10n.errorAge), findsOneWidget);
    expect((await farm.animal('0412')).birthDate, day('2021-10-20'));
  });

  testWidgets('«Отмена» and Back return to the card without saving', (
    tester,
  ) async {
    await openEdit(tester);
    await type(tester, l10n.fieldTag, '0999');
    await pressText(tester, l10n.cancel);
    expect(find.byType(AnimalScreen), findsOneWidget);

    await pressText(tester, l10n.animalEdit);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EditAnimalScreen), findsNothing);
    expect(find.byType(AnimalScreen), findsOneWidget);
    expect(await farm.animals.findByTag('0412'), isNotNull);
  });

  testWidgets('pressing «Стадо» leaves the form', (tester) async {
    await openEdit(tester);
    await openTab(tester, l10n.tabHerd);
    expect(find.byType(EditAnimalScreen), findsNothing);
    expect(find.byType(AnimalScreen), findsNothing);
  });

  testWidgets('a change made meanwhile on another phone stays', (tester) async {
    await openEdit(tester);
    final before = await farm.animal('0412');
    farm.receive(before.copyWith(motherTag: '0077'));
    await tester.pumpAndSettle();
    await type(tester, l10n.fieldTag, '0413');
    await pressText(tester, l10n.save);
    expect((await farm.animal('0413')).motherTag, '0077');
  });

  group('what a breeder writes down', () {
    /// Opens the form of a male [tag] with parents, unless told otherwise.
    Future<void> openWith(
      WidgetTester tester,
      Future<void> Function(FakeFarm farm) herd, {
      String tag = '0801',
      String language = 'ru',
    }) async {
      farm = FakeFarm(now: () => noon);
      await herd(farm);
      await pumpApp(tester, farm: farm, language: language);
      final l10n = texts(language);
      await openTab(tester, l10n.tabHerd);
      await press(tester, find.textContaining('№ $tag · '));
      await pressText(tester, l10n.animalEdit);
    }

    Future<void> calf(FakeFarm farm) => farm.addAnimal(
      '0801',
      sex: Sex.male,
      born: '2026-03-10',
      mother: '0412',
      sire: 'Буран',
      sireNo: '12345',
      inzh: 'KZL112345678',
      bought: '2026-05-01',
    );

    for (final language in ['ru', 'kk']) {
      testWidgets('$language: is changed', (tester) async {
        final l10n = texts(language);
        await openWith(tester, calf, language: language);
        expect(fieldText(tester, l10n.fieldMother), '0412');
        expect(fieldText(tester, l10n.fieldSire('cattle')), 'Буран');
        expect(fieldText(tester, l10n.fieldSireNo), '12345');
        expect(find.text('01.05.2026'), findsOneWidget);
        await type(tester, l10n.fieldSire('cattle'), 'Барон');
        await type(tester, l10n.fieldSireNo, '777');
        await type(tester, l10n.fieldInzh, 'kzl112345679');
        await type(tester, l10n.fieldIbsprNo, ' 888 ');
        await pressText(tester, l10n.save);
        final saved = await farm.animal('0801');
        expect((saved.sireTag, saved.sireNo), ('Барон', '777'));
        expect(saved.inzh, 'KZL112345679');
        expect(saved.ibsprNo, '888');
        expect(saved.purchaseDate, day('2026-05-01'));
        // All of it is on the card.
        expect(find.text(l10n.animalSire('Барон')), findsOneWidget);
        for (final line in [
          '${l10n.fieldInzh}: KZL112345679',
          '${l10n.fieldIbsprNo}: 888',
          '${l10n.fieldSireNo}: 777',
          '${l10n.importColumn('purchase_date')}: 01.05.2026',
        ]) {
          expect(find.text(line), findsOneWidget, reason: line);
        }
      });

      testWidgets('$language: error: ИНЖ', (tester) async {
        final l10n = texts(language);
        await openWith(tester, (farm) async {
          await calf(farm);
          await farm.addAnimal('0500', inzh: 'KZL112345670');
        }, language: language);
        for (final (inzh, error) in [
          ('123', l10n.errorInzh),
          ('KZL112345670', l10n.errorInzhTaken('0500')),
        ]) {
          await type(tester, l10n.fieldInzh, inzh);
          await pressText(tester, l10n.save);
          expect(find.text(error), findsOneWidget);
          expect((await farm.animal('0801')).inzh, 'KZL112345678');
        }
      });
    }

    testWidgets('does not change together with the tag', (tester) async {
      // The mother is in the herd with a new tag now, and so is a bull with
      // the name of the father.
      await openWith(tester, (farm) async {
        await farm.addAnimal(
          '0801',
          sex: Sex.male,
          born: '2026-03-10',
          mother: '0311',
          sire: 'Буран',
          sireNo: '12345',
          inzh: 'wrong',
        );
        final id = await farm.addAnimal('0311');
        await farm.animals.setTag(id, '0412');
        await farm.addAnimal('Буран', sex: Sex.male);
      });
      final before = await farm.animal('0801');
      await type(tester, l10n.fieldTag, '0802');
      await pressText(tester, l10n.save);
      final after = await farm.animal('0802');
      expect(after, before.copyWith(tag: '0802', updatedAt: after.updatedAt));
    });

    testWidgets('of a heifer has no number in the breeding register', (
      tester,
    ) async {
      await openWith(tester, (farm) => farm.addAnimal('0801'));
      expect(field(l10n.fieldIbsprNo), findsNothing);
      await pressText(tester, l10n.sex('m'));
      expect(field(l10n.fieldIbsprNo), findsOneWidget);
      await pressText(tester, l10n.species('sheep'));
      expect(field(l10n.fieldIbsprNo), findsNothing);
    });

    testWidgets('nobody is expected from a male', (tester) async {
      await openWith(
        tester,
        (farm) => farm.addAnimal('0801', due: '2027-02-01'),
      );
      await pressText(tester, l10n.sex('m'));
      await pressText(tester, l10n.save);
      expect((await farm.animal('0801')).dueDate, isNull);
    });

    testWidgets('about the register comes together with the tag', (
      tester,
    ) async {
      await openWith(
        tester,
        (farm) => farm.addAnimal('0412/1', born: '2026-12-15', noTag: true),
        tag: '0412/1',
      );
      expect(field(l10n.fieldInzh), findsNothing);
      expect(find.text(l10n.fieldRegisteredDate), findsNothing);
      await type(tester, l10n.fieldTag, '0413/1');
      await pressText(tester, l10n.save);
      expect((await farm.animal('0413/1')).tagTemp, isTrue);
    });

    testWidgets('dates go after the birth that is entered now', (tester) async {
      await openWith(
        tester,
        (farm) => farm.addAnimal('0801', born: '2026-12-25'),
      );
      await pressText(tester, l10n.ageByHand);
      await press(
        tester,
        find.descendant(
          of: find.widgetWithText(DateField, l10n.fieldPurchaseDate),
          matching: find.byIcon(Icons.calendar_today_outlined),
        ),
      );
      await tester.tap(find.text('10'));
      await tester.tap(find.text('ОК'));
      await tester.pumpAndSettle();
      expect(find.text('10.12.2026'), findsOneWidget);
    });

    testWidgets('another father does not get the number of the first', (
      tester,
    ) async {
      await openWith(tester, calf);
      await type(tester, l10n.fieldSire('cattle'), 'Барон');
      expect(fieldText(tester, l10n.fieldSireNo), '');
      await pressText(tester, l10n.save);
      final saved = await farm.animal('0801');
      expect((saved.sireTag, saved.sireNo), ('Барон', null));
    });
  });
}
