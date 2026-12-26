import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/herd/herd_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

/// Has no space left, so nothing can be saved.
class _FullPhone extends FakeFarm {
  _FullPhone() : super(now: () => noon);

  @override
  AnimalRepository get animals => _FullAnimals();
}

class _FullAnimals implements AnimalRepository {
  @override
  Stream<List<HerdEntry>> watchHerd() => Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('Disk full');
}

void main() {
  final l10n = texts('ru');

  Future<FakeFarm> pumpAdd(
    WidgetTester tester, {
    FakeFarm? farm,
    bool many = false,
    String language = 'ru',
  }) async {
    final data = await pumpApp(tester, farm: farm, language: language);
    await openTab(tester, texts(language).tabAdd);
    if (many) await pressText(tester, texts(language).addMany);
    return data;
  }

  group('one animal', () {
    testWidgets('a newborn calf takes four taps and its tag', (tester) async {
      final farm = await pumpApp(tester);
      var taps = 0;
      Future<void> tap(Finder target) async {
        taps++;
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap(tab(l10n.tabAdd));
      // The tag field already has the cursor.
      expect(
        tester.widget<TextField>(field(l10n.fieldTag)).focusNode!.hasFocus,
        isTrue,
      );
      tester.testTextInput.enterText('0801');
      await tester.pumpAndSettle();
      await tap(find.text(l10n.sex('m')));
      await tap(bornToday);
      // Scrolling is not a tap.
      await tester.ensureVisible(find.text(l10n.save));
      await tester.pumpAndSettle();
      await tap(find.text(l10n.save));

      expect(taps, lessThanOrEqualTo(4));
      final calf = await farm.animal('0801');
      expect(calf.sex, Sex.male);
      expect(calf.species, Species.cattle);
      expect(calf.birthDate, day('2026-12-25'));
      expect(calf.birthApprox, isFalse);
    });

    testWidgets('everything that was typed is saved', (tester) async {
      final farm = await pumpAdd(tester);
      await type(tester, l10n.fieldTag, ' 0120 ');
      await pressText(tester, l10n.species('sheep'));
      await type(tester, l10n.fieldMother, ' 0077 ');
      await type(tester, l10n.fieldFirstWeight, '34,5');
      await pressText(tester, l10n.save);

      final sheep = await farm.animal('0120');
      expect(sheep.species, Species.sheep);
      expect(sheep.sex, Sex.female);
      expect(sheep.motherTag, '0077');
      expect(sheep.birthDate, isNull);
      final weighing = (await farm.history('0120')).single;
      expect(weighing.kg, 34.5);
      expect(weighing.date, day('2026-12-25'));
      expect(weighing.source, WeighingSource.scale);

      // The card of the new animal opens.
      expect(find.byType(AnimalScreen), findsOneWidget);
      expect(find.text(l10n.doneAdded('0120')), findsOneWidget);
    });

    testWidgets('the date of birth is chosen in the calendar', (tester) async {
      final farm = await pumpAdd(tester);
      await type(tester, l10n.fieldTag, '0801');
      await press(tester, find.byIcon(Icons.calendar_today_outlined).first);
      await tester.tap(find.text('10'));
      await tester.tap(find.text('ОК'));
      await tester.pumpAndSettle();
      expect(find.text('10.12.2026'), findsOneWidget);
      await pressText(tester, l10n.save);
      expect((await farm.animal('0801')).birthDate, day('2026-12-10'));
    });

    testWidgets('a screen reader tells what is chosen', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpAdd(tester);
      for (final (sex, chosen) in [('f', true), ('m', false)]) {
        expect(
          tester.getSemantics(find.text(l10n.sex(sex))),
          isSemantics(
            label: l10n.sex(sex),
            hasCheckedState: true,
            isChecked: chosen,
            isInMutuallyExclusiveGroup: true,
            hasTapAction: true,
          ),
        );
      }
      semantics.dispose();
    });

    testWidgets('an age typed by hand is marked as approximate', (
      tester,
    ) async {
      final farm = await pumpAdd(tester);
      await type(tester, l10n.fieldTag, '0415');
      await pressText(tester, l10n.ageByHand);
      expect(find.text(l10n.ageByHandHint), findsOneWidget);
      await type(tester, l10n.fieldYears, '2');
      await type(tester, l10n.fieldMonths, '6');
      await pressText(tester, l10n.save);
      final cow = await farm.animal('0415');
      expect(cow.birthDate, day('2024-06-25'));
      expect(cow.birthApprox, isTrue);
    });

    testWidgets('an age that was left empty is unknown', (tester) async {
      final farm = await pumpAdd(tester);
      await type(tester, l10n.fieldTag, '0415');
      await pressText(tester, l10n.ageByHand);
      await pressText(tester, l10n.save);
      final cow = await farm.animal('0415');
      expect(cow.birthDate, isNull);
      expect(cow.birthApprox, isFalse);
    });

    testWidgets('the form is empty after saving', (tester) async {
      await pumpAdd(tester);
      await type(tester, l10n.fieldTag, '0801');
      await type(tester, l10n.fieldMother, '0412');
      await type(tester, l10n.fieldFirstWeight, '34');
      await pressText(tester, l10n.sex('m'));
      await press(tester, bornToday);
      await pressText(tester, l10n.save);
      await openTab(tester, l10n.tabAdd);
      for (final label in [
        l10n.fieldTag,
        l10n.fieldMother,
        l10n.fieldFirstWeight,
      ]) {
        expect(fieldText(tester, label), '', reason: label);
      }
      expect(find.text('25.12.2026'), findsNothing);
      expect(
        tester.widget<TextField>(field(l10n.fieldTag)).focusNode!.hasFocus,
        isTrue,
      );
    });

    testWidgets('a form that is not finished waits in its section', (
      tester,
    ) async {
      await pumpAdd(tester);
      await type(tester, l10n.fieldTag, '0801');
      await openTab(tester, l10n.tabHerd);
      await openTab(tester, l10n.tabAdd);
      expect(fieldText(tester, l10n.fieldTag), '0801');
    });

    testWidgets('the keyboard closes when another section is opened', (
      tester,
    ) async {
      await pumpAdd(tester);
      expect(tester.testTextInput.isVisible, isTrue);
      await openTab(tester, l10n.tabHerd);
      expect(tester.testTextInput.isVisible, isFalse);
      await openTab(tester, l10n.tabAdd);
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets('an error changes its language with the screen', (
      tester,
    ) async {
      // The choice of the language is saved.
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);
      await pumpAdd(tester);
      await pressText(tester, l10n.save);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 500));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.languageSwitch));
      await tester.pumpAndSettle();
      expect(find.text(texts('kk').errorTagEmpty), findsOneWidget);
    });

    testWidgets('a failure of the phone is not silent', (tester) async {
      await pumpAdd(tester, farm: _FullPhone());
      await type(tester, l10n.fieldTag, '0801');
      await pressText(tester, l10n.save);
      expect(tester.takeException(), isStateError);
      expect(find.text(l10n.errorUnknown), findsOneWidget);
      // Nothing has to be typed again.
      expect(fieldText(tester, l10n.fieldTag), '0801');
    });

    testWidgets('pressing «Сохранить» twice adds one animal', (tester) async {
      final farm = await pumpAdd(tester);
      await type(tester, l10n.fieldTag, '0801');
      final save = find.text(l10n.save);
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(await farm.herd, hasLength(1));
      await openTab(tester, l10n.tabAdd);
      expect(find.text(l10n.errorTagTaken('0801')), findsNothing);
    });

    for (final language in ['ru', 'kk']) {
      final l10n = texts(language);

      group('$language: error:', () {
        testWidgets('no tag', (tester) async {
          final farm = await pumpAdd(tester, language: language);
          await type(tester, l10n.fieldTag, '  ');
          await pressText(tester, l10n.save);
          expect(find.text(l10n.errorTagEmpty), findsOneWidget);
          expect(await farm.herd, isEmpty);
          // It goes away while the person corrects the field.
          await type(tester, l10n.fieldTag, '0');
          expect(find.text(l10n.errorTagEmpty), findsNothing);
        });

        testWidgets('the tag is taken', (tester) async {
          final farm = FakeFarm(now: () => noon);
          await farm.addAnimal('0412');
          await pumpAdd(tester, farm: farm, language: language);
          await type(tester, l10n.fieldTag, '0412 ');
          await type(tester, l10n.fieldMother, '0077');
          await pressText(tester, l10n.save);
          expect(find.text(l10n.errorTagTaken('0412')), findsOneWidget);
          expect(await farm.herd, hasLength(1));
          expect(fieldText(tester, l10n.fieldMother), '0077');
        });

        for (final kg in ['0', '1500']) {
          testWidgets('a weight of $kg kg', (tester) async {
            final farm = await pumpAdd(tester, language: language);
            await type(tester, l10n.fieldTag, '0801');
            await type(tester, l10n.fieldFirstWeight, kg);
            await pressText(tester, l10n.save);
            expect(find.text(l10n.errorKg), findsOneWidget);
            expect(await farm.herd, isEmpty);
          });
        }

        testWidgets('the year of birth instead of the age', (tester) async {
          final farm = await pumpAdd(tester, language: language);
          await type(tester, l10n.fieldTag, '0801');
          await pressText(tester, l10n.ageByHand);
          await type(tester, l10n.fieldYears, '2020');
          await pressText(tester, l10n.save);
          expect(find.text(l10n.errorAge), findsOneWidget);
          expect(await farm.herd, isEmpty);
          await type(tester, l10n.fieldYears, '6');
          expect(find.text(l10n.errorAge), findsNothing);
        });
      });
    }

    testWidgets('the first wrong field is shown on the screen', (tester) async {
      await pumpApp(tester, size: const Size(360, 640));
      await openTab(tester, l10n.tabAdd);
      await pressText(tester, l10n.save);
      expect(find.text(l10n.errorTagEmpty).hitTestable(), findsOneWidget);
    });
  });

  group('a group', () {
    testWidgets('is added with tags in a row', (tester) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('0401');
      await pumpAdd(tester, farm: farm, many: true);
      expect(find.text(l10n.addManyHint), findsOneWidget);
      await type(tester, l10n.fieldFromTag, '0400');
      await type(tester, l10n.fieldCount, '3');
      await pressText(tester, l10n.sex('m'));
      await pressText(tester, l10n.ageByHand);
      await type(tester, l10n.fieldYears, '1');
      await pressText(tester, l10n.addManySubmit);

      expect(
        {for (final a in await farm.herd) a.tag},
        {'0400', '0401', '0402'},
      );
      final added = await farm.animal('0402');
      expect(added.sex, Sex.male);
      expect(added.birthDate, day('2025-12-25'));
      expect(added.birthApprox, isTrue);
      expect(find.byType(HerdScreen), findsOneWidget);
      expect(find.text(l10n.doneAddedMany(2, 1)), findsOneWidget);
    });

    testWidgets('of 300 is allowed', (tester) async {
      final farm = await pumpAdd(tester, many: true);
      await type(tester, l10n.fieldFromTag, '1');
      await type(tester, l10n.fieldCount, '300');
      await pressText(tester, l10n.addManySubmit);
      expect(await farm.herd, hasLength(300));
    });

    testWidgets('the whole herd is shown afterwards', (tester) async {
      await pumpApp(tester, farm: await sampleFarm());
      await openTab(tester, l10n.tabHerd);
      await type(tester, l10n.herdSearch, '0412');
      await openTab(tester, l10n.tabAdd);
      await pressText(tester, l10n.addMany);
      await type(tester, l10n.fieldFromTag, '0001');
      await type(tester, l10n.fieldCount, '1');
      await pressText(tester, l10n.addManySubmit);
      expect(find.textContaining('№ 0001'), findsOneWidget);
    });

    testWidgets('opens from the empty herd', (tester) async {
      await pumpApp(tester);
      await pressText(tester, l10n.emptyAddMany);
      expect(find.text(l10n.addManySubmit), findsOneWidget);
      // Also after the switch here was moved.
      await pressText(tester, l10n.addOne);
      expect(find.text(l10n.addManySubmit), findsNothing);
      await openTab(tester, l10n.tabToday);
      await pressText(tester, l10n.emptyAddMany);
      expect(find.text(l10n.addManySubmit), findsOneWidget);
    });

    for (final language in ['ru', 'kk']) {
      final l10n = texts(language);

      testWidgets('$language: error: no first tag', (tester) async {
        final farm = await pumpAdd(tester, many: true, language: language);
        await type(tester, l10n.fieldCount, '5');
        await pressText(tester, l10n.addManySubmit);
        expect(find.text(l10n.errorTagEmpty), findsOneWidget);
        expect(await farm.herd, isEmpty);
      });

      for (final count in ['', '0', '301']) {
        testWidgets('$language: error: «$count» animals', (tester) async {
          final farm = await pumpAdd(tester, many: true, language: language);
          await type(tester, l10n.fieldFromTag, '0400');
          await type(tester, l10n.fieldCount, count);
          await pressText(tester, l10n.addManySubmit);
          expect(find.text(l10n.errorCount), findsOneWidget);
          expect(await farm.herd, isEmpty);
        });
      }

      testWidgets('$language: error: a wrong age', (tester) async {
        final farm = await pumpAdd(tester, many: true, language: language);
        await type(tester, l10n.fieldFromTag, '0400');
        await type(tester, l10n.fieldCount, '5');
        await pressText(tester, l10n.ageByHand);
        await type(tester, l10n.fieldYears, '51');
        await pressText(tester, l10n.addManySubmit);
        expect(find.text(l10n.errorAge), findsOneWidget);
        expect(await farm.herd, isEmpty);
      });
    }
  });
}
