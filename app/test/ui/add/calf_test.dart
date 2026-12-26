import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/animal/date_field.dart';
import 'package:app/ui/animal/no_tag_card.dart';
import 'package:app/ui/common/farm_data.dart';
import 'package:app/ui/shell/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

/// A calf that is born on the farm: without a tag, with its mother and father.
/// And an animal that is bought.
void main() {
  final l10n = texts('ru');
  final clear = find.byTooltip('Удалить текст');

  Future<FakeFarm> pumpAdd(
    WidgetTester tester, {
    String language = 'ru',
    Future<void> Function(FakeFarm farm)? herd,
  }) async {
    final farm = FakeFarm(now: () => noon);
    await (herd?.call(farm) ?? farm.addAnimal('0412', due: '2026-12-01'));
    await pumpApp(tester, farm: farm, language: language);
    await openTab(tester, texts(language).tabAdd);
    return farm;
  }

  /// Opens the calendar of [label] and chooses [dayOfMonth] in this month.
  Future<void> chooseDay(
    WidgetTester tester,
    String label,
    int dayOfMonth,
  ) async {
    await press(
      tester,
      find.descendant(
        of: find.widgetWithText(DateField, label),
        matching: find.byIcon(Icons.calendar_today_outlined),
      ),
    );
    await tester.tap(find.text('$dayOfMonth').last);
    await tester.tap(find.text('ОК'));
    await tester.pumpAndSettle();
  }

  for (final language in ['ru', 'kk']) {
    final l10n = texts(language);

    group(language, () {
      testWidgets('a calf without a tag takes four taps after its mother', (
        tester,
      ) async {
        final farm = await pumpAdd(tester, language: language);
        await pressText(tester, l10n.fieldTagTemp);
        // The cursor is already in the field.
        expect(
          tester.widget<TextField>(field(l10n.fieldMother)).focusNode!.hasFocus,
          isTrue,
        );
        tester.testTextInput.enterText('0412');
        await tester.pumpAndSettle();

        var taps = 0;
        Future<void> tap(String text) async {
          // Scrolling is not a tap.
          await tester.ensureVisible(find.text(text));
          await tester.pumpAndSettle();
          taps++;
          await tester.tap(find.text(text));
          await tester.pumpAndSettle();
        }

        await tap(l10n.sex('m'));
        await tap(l10n.save);
        expect(taps, lessThanOrEqualTo(4));

        final calf = await farm.animal('0412/1');
        expect(calf.tagTemp, isTrue);
        expect(calf.motherTag, '0412');
        expect(calf.sex, Sex.male);
        expect(calf.species, Species.cattle);
        expect(calf.birthDate, day('2026-12-25'));
        expect(calf.birthApprox, isFalse);
        // She has calved.
        expect((await farm.animal('0412')).dueDate, isNull);
        // Its card opens and says what to do when it gets a tag.
        expect(find.byType(AnimalScreen), findsOneWidget);
        expect(find.byType(NoTagCard), findsOneWidget);
        expect(find.text(l10n.tagPlaced), findsOneWidget);
      });

      testWidgets('a calf is recorded from the card of its mother', (
        tester,
      ) async {
        final farm = FakeFarm(now: () => noon);
        await farm.addAnimal('0412', due: '2026-12-01');
        await pumpApp(tester, farm: farm, language: language);
        await openTab(tester, l10n.tabHerd);
        await press(tester, find.textContaining('№ 0412 · '));
        await pressText(tester, l10n.dueAddYoung('cattle'));
        await pressText(tester, l10n.sex('m'));
        await pressText(tester, l10n.save);

        final calf = await farm.animal('0412/1');
        expect((calf.tagTemp, calf.motherTag), (true, '0412'));
        expect((calf.species, calf.sex), (Species.cattle, Sex.male));
        expect(calf.birthDate, day('2026-12-25'));
        expect((await farm.animal('0412')).dueDate, isNull);
        expect(find.byType(NoTagCard), findsOneWidget);
      });

      testWidgets('a father who is not in the herd has a number', (
        tester,
      ) async {
        final farm = await pumpAdd(tester, language: language);
        await type(tester, l10n.fieldTag, '0801');
        expect(field(l10n.fieldSireNo), findsNothing);
        await type(tester, l10n.fieldSire('cattle'), 'Буран');
        await type(tester, l10n.fieldSireNo, ' 12345 ');
        await pressText(tester, l10n.save);
        final calf = await farm.animal('0801');
        expect((calf.sireTag, calf.sireNo), ('Буран', '12345'));
        expect(calf.tagTemp, isFalse);
        expect(find.text(l10n.animalSire('Буран')), findsOneWidget);
        expect(find.text('${l10n.fieldSireNo}: 12345'), findsOneWidget);
      });

      testWidgets('the number in the state register is checked', (
        tester,
      ) async {
        final farm = await pumpAdd(
          tester,
          language: language,
          herd: (farm) => farm.addAnimal('0412', inzh: 'KZL112345678'),
        );
        await type(tester, l10n.fieldTag, '0801');
        for (final (number, error) in [
          ('KZL11234567', l10n.errorInzh),
          ('kzl1 1234 5678', l10n.errorInzhTaken('0412')),
        ]) {
          await type(tester, l10n.fieldInzh, number);
          await pressText(tester, l10n.save);
          expect(find.text(error), findsOneWidget);
          expect(await farm.herd, hasLength(1));
        }
        await type(tester, l10n.fieldInzh, 'kzl1 1234 5679');
        expect(find.text(l10n.errorInzhTaken('0412')), findsNothing);
        await pressText(tester, l10n.save);
        expect((await farm.animal('0801')).inzh, 'KZL112345679');
      });
    });
  }

  group('a temporary number', () {
    testWidgets('is the next free one', (tester) async {
      await pumpAdd(
        tester,
        herd: (farm) async {
          await farm.addAnimal('0412');
          await farm.addAnimal('0412/1', noTag: true);
        },
      );
      await pressText(tester, l10n.fieldTagTemp);
      expect(fieldText(tester, l10n.fieldTag), '');
      await type(tester, l10n.fieldMother, '0412');
      expect(fieldText(tester, l10n.fieldTag), '0412/2');
    });

    testWidgets('changes when another phone takes it', (tester) async {
      final farm = await pumpAdd(tester);
      await pressText(tester, l10n.fieldTagTemp);
      await type(tester, l10n.fieldMother, '0412');
      expect(fieldText(tester, l10n.fieldTag), '0412/1');
      await farm.addAnimal('0412/1', noTag: true);
      await tester.pumpAndSettle();
      expect(fieldText(tester, l10n.fieldTag), '0412/2');
    });

    testWidgets('that was corrected stays', (tester) async {
      final farm = await pumpAdd(tester);
      await pressText(tester, l10n.fieldTagTemp);
      await type(tester, l10n.fieldMother, '0412');
      await type(tester, l10n.fieldTag, 'белый');
      await type(tester, l10n.fieldMother, '0413');
      expect(fieldText(tester, l10n.fieldTag), 'белый');
      await pressText(tester, l10n.save);
      final calf = await farm.animal('белый');
      expect((calf.tagTemp, calf.motherTag), (true, '0413'));
    });

    testWidgets('is typed when the mother is not known', (tester) async {
      final farm = await pumpAdd(tester);
      await pressText(tester, l10n.fieldTagTemp);
      await pressText(tester, l10n.save);
      expect(find.text(l10n.errorTagEmpty), findsOneWidget);
      // The number that is made up later takes the error away.
      await type(tester, l10n.fieldMother, '0412');
      expect(find.text(l10n.errorTagEmpty), findsNothing);
      await type(tester, l10n.fieldMother, '');
      await type(tester, l10n.fieldTag, '1');
      await pressText(tester, l10n.save);
      expect((await farm.animal('1')).tagTemp, isTrue);
    });

    testWidgets('goes away together with the choice', (tester) async {
      final farm = await pumpAdd(tester);
      await pressText(tester, l10n.fieldTagTemp);
      await type(tester, l10n.fieldMother, '0412');
      expect(find.text('25.12.2026'), findsOneWidget);
      expect(field(l10n.fieldInzh), findsNothing);
      await pressText(tester, l10n.fieldTagTemp);
      expect(fieldText(tester, l10n.fieldTag), '');
      // Nobody has said that it was born today.
      expect(find.text('25.12.2026'), findsNothing);
      expect(field(l10n.fieldInzh), findsOneWidget);
      expect(fieldText(tester, l10n.fieldMother), '0412');
      await type(tester, l10n.fieldTag, '0801');
      await pressText(tester, l10n.save);
      expect((await farm.animal('0801')).tagTemp, isFalse);
    });

    testWidgets('does not replace a number typed before', (tester) async {
      await pumpAdd(tester);
      await type(tester, l10n.fieldTag, '0801');
      await pressText(tester, l10n.fieldTagTemp);
      await type(tester, l10n.fieldMother, '0412');
      expect(fieldText(tester, l10n.fieldTag), '0801');
      await pressText(tester, l10n.fieldTagTemp);
      expect(fieldText(tester, l10n.fieldTag), '0801');
    });

    testWidgets('is not made up for the next animal', (tester) async {
      await pumpAdd(tester);
      await pressText(tester, l10n.fieldTagTemp);
      await type(tester, l10n.fieldMother, '0412');
      await pressText(tester, l10n.save);
      await openTab(tester, l10n.tabAdd);
      expect(fieldText(tester, l10n.fieldTag), '');
      expect(fieldText(tester, l10n.fieldMother), '');
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(find.text('25.12.2026'), findsNothing);
    });

    testWidgets('of a twin comes after the first one', (tester) async {
      final farm = await pumpAdd(tester);
      for (var twin = 1; twin <= 2; twin++) {
        await openTab(tester, l10n.tabAdd);
        await pressText(tester, l10n.fieldTagTemp);
        await type(tester, l10n.fieldMother, '0412');
        await pressText(tester, l10n.save);
        // Until the message goes away, it covers the bottom of the screen.
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
      }
      expect([
        for (final animal in await farm.herd) animal.tag,
      ], unorderedEquals(['0412', '0412/1', '0412/2']));
    });
  });

  group('the form opened from the card of the mother', () {
    Future<void> openFrom(
      WidgetTester tester,
      String mother, {
      Species species = Species.cattle,
    }) async {
      await openTab(tester, l10n.tabHerd);
      await press(tester, find.textContaining('№ $mother · ').first);
      await pressText(tester, l10n.dueAddYoung(species.code));
    }

    testWidgets('is for the lambs of a sheep that nobody expected', (
      tester,
    ) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('0120', species: Species.sheep);
      await pumpApp(tester, farm: farm);
      for (var twin = 1; twin <= 2; twin++) {
        await openFrom(tester, '0120', species: Species.sheep);
        await pressText(tester, l10n.save);
        // Until the message goes away, it covers the bottom of the screen.
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        final lamb = await farm.animal('0120/$twin');
        expect((lamb.species, lamb.motherTag), (Species.sheep, '0120'));
      }
    });

    testWidgets('does not keep the animal that was begun there', (
      tester,
    ) async {
      final farm = await pumpAdd(tester);
      await type(tester, l10n.fieldTag, '0500');
      await type(tester, l10n.fieldSire('cattle'), 'Буран');
      await pressText(tester, l10n.addMany);
      await openFrom(tester, '0412');
      expect(fieldText(tester, l10n.fieldTag), '0412/1');
      await pressText(tester, l10n.save);
      expect((await farm.animal('0412/1')).sireTag, isNull);
    });

    testWidgets('knows the species of a mother whose tag is doubled', (
      tester,
    ) async {
      final farm = FakeFarm(now: () => noon);
      final id = await farm.addAnimal(
        '0120',
        species: Species.sheep,
        tagConflict: true,
      );
      farm.receive((await farm.animal('0120')).copyWith(id: '$id-2'));
      await pumpApp(tester, farm: farm);
      await openFrom(tester, '0120', species: Species.sheep);
      await pressText(tester, l10n.save);
      expect((await farm.animal('0120/1')).species, Species.sheep);
    });

    testWidgets('makes the number up again when the herd is read late', (
      tester,
    ) async {
      final farm = FakeFarm(now: () => noon);
      final id = await farm.addAnimal('0412');
      await farm.addAnimal('0412/1', born: '2026-12-25', noTag: true);
      await pumpApp(
        tester,
        farm: farm,
        address: Routes.animal(id),
        overrides: [
          herdProvider.overrideWith((ref) async* {
            await Future<void>.delayed(const Duration(milliseconds: 100));
            yield* farm.animals.watchHerd();
          }),
        ],
      );
      await pressText(tester, l10n.dueAddYoung('cattle'));
      expect(fieldText(tester, l10n.fieldTag), '0412/2');
    });
  });

  testWidgets('the date of birth that was chosen stays', (tester) async {
    final farm = await pumpAdd(tester);
    await chooseDay(tester, l10n.ageByDate, 20);
    await pressText(tester, l10n.fieldTagTemp);
    expect(find.text('20.12.2026'), findsOneWidget);
    await type(tester, l10n.fieldMother, '0412');
    await pressText(tester, l10n.save);
    expect((await farm.animal('0412/1')).birthDate, day('2026-12-20'));
  });

  group('the mother', () {
    testWidgets('is shown, so that a mistake is seen', (tester) async {
      await pumpAdd(
        tester,
        herd: (farm) async {
          await farm.addAnimal('0412', weighed: scale('2026-12-01', 512.5));
          for (final tag in ['0901', '0902']) {
            final id = await farm.addAnimal('old $tag');
            await farm.animals.setTag(id, '0311');
            await farm.animals.setTag(id, tag);
          }
        },
      );
      await type(tester, l10n.fieldMother, '04');
      expect(find.text(l10n.errorTagUnknown('04')), findsNothing);
      await type(tester, l10n.fieldMother, '0412');
      expect(
        find.text('№ 0412 · Корова · 6 лет 11 мес · 512,5\u00a0кг'),
        findsOneWidget,
      );
      await type(tester, l10n.fieldMother, '0413');
      expect(find.text(l10n.errorTagUnknown('0413')), findsOneWidget);
      // Both had this tag before, and nobody has it now.
      await type(tester, l10n.fieldMother, '0311');
      expect(find.text('№ 0901 · Корова\n№ 0902 · Корова'), findsOneWidget);
    });

    testWidgets('who is a bull, has left or has a tag twice is told', (
      tester,
    ) async {
      await pumpAdd(
        tester,
        herd: (farm) async {
          await farm.addAnimal('0508');
          farm.receive(
            (await farm.animal('0508')).copyWith(id: 'x', tagConflict: true),
          );
          final sold = await farm.addAnimal('0300');
          await farm.animals.leave(
            sold,
            date: day('2026-11-20'),
            reason: LeftReason.sold,
          );
          await farm.addAnimal('0600', sex: Sex.male);
        },
      );
      await type(tester, l10n.fieldMother, '0600');
      expect(find.textContaining('№ 0600 · Бык · '), findsOneWidget);
      await type(tester, l10n.fieldMother, '0300');
      expect(find.text('№ 0300 · Корова · Продано 20.11.2026'), findsOneWidget);
      await type(tester, l10n.fieldMother, '0508');
      expect(find.text(l10n.todayTagConflict('0508')), findsOneWidget);
    });

    testWidgets('whose number is not finished is told after the field', (
      tester,
    ) async {
      await pumpAdd(tester);
      await type(tester, l10n.fieldMother, '041');
      expect(find.text(l10n.errorTagUnknown('041')), findsNothing);
      await tester.showKeyboard(field(l10n.fieldFirstWeight));
      await tester.pumpAndSettle();
      expect(find.text(l10n.errorTagUnknown('041')), findsOneWidget);
    });

    testWidgets('gives her species only while she is the mother', (
      tester,
    ) async {
      final farm = await pumpAdd(
        tester,
        herd: (farm) => farm.addAnimal('41', species: Species.sheep),
      );
      await type(tester, l10n.fieldTag, '0801');
      await type(tester, l10n.fieldMother, '41');
      expect(field(l10n.fieldSire('sheep')), findsOneWidget);
      // It was a beginning of another number.
      await type(tester, l10n.fieldMother, '412');
      expect(field(l10n.fieldSire('cattle')), findsOneWidget);
      // On the farm where the calf was bought it is a cow.
      await type(tester, l10n.fieldMother, '41');
      await chooseDay(tester, l10n.fieldPurchaseDate, 10);
      expect(field(l10n.fieldSire('cattle')), findsOneWidget);
      await pressText(tester, l10n.save);
      expect((await farm.animal('0801')).species, Species.cattle);
    });

    testWidgets('gives her species to the young', (tester) async {
      final farm = await pumpAdd(
        tester,
        herd: (farm) =>
            farm.addAnimal('0120', species: Species.sheep, due: '2027-01-01'),
      );
      await pressText(tester, l10n.fieldTagTemp);
      await type(tester, l10n.fieldMother, '0120');
      expect(field(l10n.fieldSire('sheep')), findsOneWidget);
      await pressText(tester, l10n.save);
      final lamb = await farm.animal('0120/1');
      expect(lamb.species, Species.sheep);
      expect(find.text('Мать: № 0120'), findsOneWidget);
    });

    testWidgets('is found by her old tag, and written with the new one', (
      tester,
    ) async {
      final farm = await pumpAdd(
        tester,
        herd: (farm) async {
          final id = await farm.addAnimal('0311');
          await farm.animals.setTag(id, '0412');
        },
      );
      await pressText(tester, l10n.fieldTagTemp);
      await type(tester, l10n.fieldMother, '0311');
      expect(fieldText(tester, l10n.fieldTag), '0412/1');
      await pressText(tester, l10n.save);
      expect((await farm.animal('0412/1')).motherTag, '0412');
    });
  });

  group('the father', () {
    Future<void> herd(FakeFarm farm) async {
      await farm.addAnimal('0412');
      await farm.addAnimal('0508', sex: Sex.male);
      await farm.addAnimal('0601', born: '2026-03-01', sire: '0508');
      await farm.addAnimal(
        '0602',
        born: '2026-03-05',
        sire: 'Буран',
        sireNo: '12345',
      );
      await farm.addAnimal(
        '0121',
        species: Species.sheep,
        born: '2026-03-05',
        sire: 'Ақтай',
      );
    }

    testWidgets('of the last calves is on a button and is not chosen', (
      tester,
    ) async {
      final farm = await pumpAdd(tester, herd: herd);
      expect(find.widgetWithText(OutlinedButton, 'Буран'), findsOneWidget);
      expect(find.widgetWithText(OutlinedButton, '0508'), findsOneWidget);
      expect(find.text('Ақтай'), findsNothing);
      await type(tester, l10n.fieldTag, '0801');
      await pressText(tester, l10n.save);
      final calf = await farm.animal('0801');
      expect((calf.sireTag, calf.sireNo), (null, null));
    });

    testWidgets('chosen with a button has his number', (tester) async {
      final farm = await pumpAdd(tester, herd: herd);
      await type(tester, l10n.fieldTag, '0801');
      await pressText(tester, 'Буран');
      expect(fieldText(tester, l10n.fieldSire('cattle')), 'Буран');
      expect(fieldText(tester, l10n.fieldSireNo), '12345');
      expect(find.widgetWithText(FilledButton, 'Буран'), findsOneWidget);
      await pressText(tester, l10n.save);
      final calf = await farm.animal('0801');
      expect((calf.sireTag, calf.sireNo), ('Буран', '12345'));
    });

    testWidgets('another one does not get his number', (tester) async {
      final farm = await pumpAdd(tester, herd: herd);
      await type(tester, l10n.fieldTag, '0801');
      await pressText(tester, 'Буран');
      await type(tester, l10n.fieldSire('cattle'), 'Барон');
      expect(fieldText(tester, l10n.fieldSireNo), '');
      await pressText(tester, l10n.save);
      final calf = await farm.animal('0801');
      expect((calf.sireTag, calf.sireNo), ('Барон', null));
    });

    testWidgets('who is in the herd has his number on his own card', (
      tester,
    ) async {
      final farm = await pumpAdd(tester, herd: herd);
      await type(tester, l10n.fieldTag, '0801');
      await type(tester, l10n.fieldSire('cattle'), '0508');
      expect(find.textContaining('№ 0508 · Бык'), findsOneWidget);
      expect(field(l10n.fieldSireNo), findsNothing);
      await pressText(tester, l10n.save);
      final calf = await farm.animal('0801');
      expect((calf.sireTag, calf.sireNo), ('0508', null));
    });

    testWidgets('from another farm can have the number of a cow here', (
      tester,
    ) async {
      final farm = await pumpAdd(tester, herd: herd);
      await type(tester, l10n.fieldTag, '0801');
      // Not while it can still be the bull 0508.
      await type(tester, l10n.fieldSire('cattle'), '05');
      expect(field(l10n.fieldSireNo), findsNothing);
      await type(tester, l10n.fieldSire('cattle'), '0412');
      expect(find.textContaining('№ 0412 · Корова · '), findsOneWidget);
      await type(tester, l10n.fieldSireNo, '777');
      await pressText(tester, l10n.save);
      final calf = await farm.animal('0801');
      expect((calf.sireTag, calf.sireNo), ('0412', '777'));
    });

    testWidgets('of a lamb is a ram', (tester) async {
      await pumpAdd(tester, herd: herd);
      await pressText(tester, l10n.species('sheep'));
      expect(field(l10n.fieldSire('sheep')), findsOneWidget);
      expect(find.text('Ақтай'), findsOneWidget);
      expect(find.text('Буран'), findsNothing);
      await type(tester, l10n.fieldSire('sheep'), 'Қара');
      expect(field(l10n.fieldSireNo), findsNothing);
    });
  });

  group('a bought animal', () {
    testWidgets('has the date', (tester) async {
      final farm = await pumpAdd(tester);
      await type(tester, l10n.fieldTag, '0801');
      await chooseDay(tester, l10n.fieldPurchaseDate, 10);
      // Her namesake here is not the mother.
      await type(tester, l10n.fieldMother, '0412');
      expect(find.textContaining('№ 0412 · Корова'), findsNothing);
      await pressText(tester, l10n.save);
      final bought = await farm.animal('0801');
      expect(bought.purchaseDate, day('2026-12-10'));
      expect(bought.motherTag, '0412');
      expect((await farm.animal('0412')).dueDate, isNotNull);
      await openTab(tester, l10n.tabAdd);
      expect(find.text('10.12.2026'), findsNothing);
    });

    testWidgets('was not born today', (tester) async {
      await pumpAdd(tester);
      await pressText(tester, l10n.fieldTagTemp);
      expect(find.text('25.12.2026'), findsOneWidget);
      await chooseDay(tester, l10n.fieldPurchaseDate, 10);
      expect(find.text('25.12.2026'), findsNothing);
      await press(tester, clear);
      expect(find.text('10.12.2026'), findsNothing);
    });

    testWidgets('of a group was not born today', (tester) async {
      final farm = await pumpAdd(tester);
      await pressText(tester, l10n.fieldTagTemp);
      await pressText(tester, l10n.addMany);
      expect(find.text('25.12.2026'), findsNothing);
      await pressText(tester, l10n.addOne);
      expect(find.text('25.12.2026'), findsOneWidget);
      await pressText(tester, l10n.addMany);
      await type(tester, l10n.fieldFromTag, '0900');
      await type(tester, l10n.fieldCount, '2');
      await pressText(tester, l10n.addManySubmit);
      expect((await farm.animal('0901')).birthDate, isNull);
    });

    testWidgets('can be one of a group', (tester) async {
      final farm = await pumpAdd(tester);
      await pressText(tester, l10n.addMany);
      await type(tester, l10n.fieldFromTag, '0900');
      await type(tester, l10n.fieldCount, '3');
      await chooseDay(tester, l10n.fieldPurchaseDate, 10);
      await pressText(tester, l10n.addManySubmit);
      for (final tag in ['0900', '0901', '0902']) {
        expect((await farm.animal(tag)).purchaseDate, day('2026-12-10'));
      }
    });
  });
}
