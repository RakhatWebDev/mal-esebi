import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/animal/edit_animal_screen.dart';
import 'package:flutter_test/flutter_test.dart';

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
    expect(find.text('№ 0412'), findsOneWidget);

    await pressText(tester, l10n.animalEdit);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EditAnimalScreen), findsNothing);
    expect(find.text('№ 0412'), findsOneWidget);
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
}
