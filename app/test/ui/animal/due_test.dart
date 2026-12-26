import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/due_card.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

/// The month of an expected calving on the card of an animal.
void main() {
  final l10n = texts('ru');

  Future<FakeFarm> openCard(
    WidgetTester tester, {
    Species species = Species.cattle,
    Sex sex = Sex.female,
    String born = '2020-01-01',
    String? due,
    String language = 'ru',
  }) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal(
      '0412',
      species: species,
      sex: sex,
      born: born,
      due: due,
    );
    await pumpApp(tester, farm: farm, language: language);
    await openTab(tester, texts(language).tabHerd);
    await press(tester, find.textContaining('№ 0412 · '));
    return farm;
  }

  for (final (language, march, past) in [
    ('ru', 'март 2027', 'ноябрь 2026'),
    ('kk', 'наурыз 2027', 'қараша 2026'),
  ]) {
    final l10n = texts(language);

    testWidgets('$language: the month is chosen and cleared', (tester) async {
      final farm = await openCard(tester, language: language);
      expect(find.text(l10n.dueLabel('cattle')), findsOneWidget);
      expect(find.text(l10n.dueNone), findsNothing);
      await pressText(tester, l10n.dueChoose);
      await tester.tap(find.text(march));
      await tester.pumpAndSettle();
      expect((await farm.animal('0412')).dueDate, day('2027-03-01'));
      expect(find.text(march), findsOneWidget);
      expect(find.text(l10n.doneDue('0412', march)), findsOneWidget);

      await pressText(tester, l10n.dueNone);
      expect((await farm.animal('0412')).dueDate, isNull);
      expect(find.text(march), findsNothing);
    });

    testWidgets('$language: a month that has passed is told', (tester) async {
      await openCard(tester, due: '2026-11-01', language: language);
      expect(find.text(past), findsOneWidget);
      expect(find.text(l10n.duePast), findsOneWidget);
    });

    testWidgets('$language: a sheep is expected to lamb', (tester) async {
      await openCard(tester, species: Species.sheep, language: language);
      expect(find.text(l10n.dueLabel('sheep')), findsOneWidget);
    });
  }

  for (final (species, last, next) in [
    (Species.cattle, 'сентябрь 2027', 'октябрь 2027'),
    (Species.sheep, 'май 2027', 'июнь 2027'),
  ]) {
    testWidgets('${species.code}: the months of one pregnancy are offered', (
      tester,
    ) async {
      final farm = await openCard(tester, species: species, due: '2027-02-01');
      await pressText(tester, l10n.dueChoose);
      expect(find.text('декабрь 2026'), findsOneWidget);
      expect(find.text('ноябрь 2026'), findsNothing);
      expect(find.text(last), findsOneWidget);
      expect(find.text(next), findsNothing);
      await pressText(tester, l10n.cancel);
      expect((await farm.animal('0412')).dueDate, day('2027-02-01'));
    });
  }

  testWidgets('a screen reader tells which month is chosen', (tester) async {
    final semantics = tester.ensureSemantics();
    await openCard(tester, due: '2027-02-01');
    await pressText(tester, l10n.dueChoose);
    for (final (month, chosen) in [
      ('февраль 2027', true),
      ('март 2027', false),
    ]) {
      final button = find.descendant(
        of: find.byType(Dialog),
        matching: find.text(month),
      );
      expect(
        tester.getSemantics(button).flagsCollection.isSelected.toBoolOrNull(),
        chosen ? isTrue : isNot(isTrue),
        reason: month,
      );
    }
    semantics.dispose();
  });

  for (final (name, sex, born) in [
    ('a bull', Sex.male, '2020-01-01'),
    ('a calf', Sex.female, '2026-06-01'),
  ]) {
    testWidgets('$name is not asked about', (tester) async {
      await openCard(tester, sex: sex, born: born);
      expect(find.byType(DueCard), findsNothing);
    });
  }

  testWidgets('a mistake on a calf can be corrected', (tester) async {
    final farm = await openCard(tester, born: '2026-06-01', due: '2027-02-01');
    await pressText(tester, l10n.dueNone);
    expect((await farm.animal('0412')).dueDate, isNull);
    expect(find.byType(DueCard), findsNothing);
  });

  for (final (size, scale, columns) in [
    (const Size(320, 568), 1.0, 2),
    (const Size(360, 640), 2.0, 1),
  ]) {
    testWidgets('${size.width}, text x$scale: words of the months are whole', (
      tester,
    ) async {
      final kk = texts('kk');
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('0412', due: '2027-02-01');
      await pumpApp(
        tester,
        farm: farm,
        language: 'kk',
        size: size,
        textScale: scale,
      );
      await openTab(tester, kk.tabHerd);
      await press(tester, find.textContaining('№ 0412 · '));
      await pressText(tester, kk.dueChoose);
      final december = find.descendant(
        of: find.byType(Dialog),
        matching: find.text('желтоқсан 2026'),
      );
      final january = find.descendant(
        of: find.byType(Dialog),
        matching: find.text('қаңтар 2027'),
      );
      expect(
        tester.getTopLeft(december).dy == tester.getTopLeft(january).dy ||
            tester.getCenter(december).dy == tester.getCenter(january).dy,
        columns == 2,
      );
      // A broken word takes one more line.
      final line = tester.renderObject<RenderParagraph>(december);
      expect(
        line.getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: 9),
        ),
        hasLength(1),
      );
    });
  }
}
