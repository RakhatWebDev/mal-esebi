import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/animal/choice.dart';
import 'package:app/ui/common/animal_row.dart';
import 'package:app/ui/reports/mark_left_screen.dart';
import 'package:app/ui/shell/app_bottom_bar.dart';
import 'package:app/ui/shell/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

/// Has no space left, so nothing can be saved.
class _FullPhone extends FakeFarm {
  _FullPhone() : super(now: () => noon);

  @override
  late final AnimalRepository animals = _ReadOnly(super.animals);
}

class _ReadOnly implements AnimalRepository {
  _ReadOnly(this._animals);

  final AnimalRepository _animals;

  @override
  Stream<List<HerdEntry>> watchHerd() => _animals.watchHerd();

  @override
  Stream<List<HerdEntry>> watchLeft() => _animals.watchLeft();

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('Disk full');
}

/// «Отметить подряд» of those that left.
void main() {
  final l10n = texts('ru');

  Future<FakeFarm> openMarking(
    WidgetTester tester, {
    FakeFarm? farm,
    List<String> tags = const ['0412', '0413', '0414'],
    String language = 'ru',
    Size size = iPhonePro,
  }) async {
    final data = farm ?? FakeFarm(now: () => noon);
    for (final tag in tags) {
      await data.addAnimal(tag, sex: Sex.male, born: '2025-03-01');
    }
    await pumpApp(tester, farm: data, language: language, size: size);
    GoRouter.of(tester.element(find.byType(AppBottomBar))).go(Routes.markLeft);
    await tester.pumpAndSettle();
    expect(find.byType(MarkLeftScreen), findsOneWidget);
    return data;
  }

  Future<void> chooseReason(
    WidgetTester tester,
    String code, {
    String language = 'ru',
  }) => press(
    tester,
    find.descendant(
      of: find.byType(Choice<LeftReason?>),
      matching: find.text(texts(language).leftReason(code)),
    ),
  );

  Future<void> chooseDay(WidgetTester tester, String day, String ok) async {
    await press(tester, find.byIcon(Icons.calendar_today_outlined));
    await tester.tap(find.text(day));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ok));
    await tester.pumpAndSettle();
  }

  /// Types with the keyboard that is open, into the field with the cursor.
  Future<void> enter(WidgetTester tester, String text) async {
    expect(tester.testTextInput.isVisible, isTrue, reason: text);
    tester.testTextInput.enterText(text);
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
  }

  Future<List<HerdEntry>> left(FakeFarm farm) => now(farm.animals.watchLeft());

  List<String> marked(WidgetTester tester) => [
    for (final row in tester.widgetList<AnimalRow>(find.byType(AnimalRow)))
      row.tag,
  ];

  for (final (language, ok) in [('ru', 'ОК'), ('kk', 'Иә')]) {
    final l10n = texts(language);

    testWidgets('$language: 30 steers in a row, the reason and the day once', (
      tester,
    ) async {
      final tags = [for (var i = 1; i <= 30; i++) '${700 + i}'];
      final farm = await openMarking(
        tester,
        tags: [...tags, '0800'],
        language: language,
      );
      await chooseReason(tester, 'sold', language: language);
      await chooseDay(tester, '20', ok);
      // From here on only the keyboard is used.
      for (final (i, tag) in tags.indexed) {
        await enter(tester, tag);
        await enter(tester, '${400 + i},5');
        await enter(tester, '${300000 + i}');
        expect(find.text(l10n.doneLeft(tag)), findsOneWidget);
        expect(fieldText(tester, l10n.fieldTag), '');
        expect(fieldText(tester, l10n.fieldFirstWeight), '');
        expect(fieldText(tester, l10n.fieldSalePrice), '');
      }

      expect([for (final animal in await farm.herd) animal.tag], ['0800']);
      final gone = {for (final animal in await left(farm)) animal.tag: animal};
      expect(gone.keys.toSet(), tags.toSet());
      for (final (i, tag) in tags.indexed) {
        final animal = gone[tag]!;
        expect(animal.leftReason, LeftReason.sold, reason: tag);
        expect(animal.leftDate, day('2026-12-20'), reason: tag);
        expect(animal.salePrice, 300000 + i, reason: tag);
        expect(animal.lastWeighing!.kg, 400.5 + i, reason: tag);
        expect(animal.lastWeighing!.date, day('2026-12-20'), reason: tag);
      }
      expect(find.text(l10n.markedMany(30)), findsOneWidget);
    });

    testWidgets('$language: only the number for those that died', (
      tester,
    ) async {
      final farm = await openMarking(tester, language: language);
      await chooseReason(tester, 'died', language: language);
      expect(find.text(l10n.fieldFirstWeight), findsNothing);
      await enter(tester, '0412');
      await enter(tester, '0413');
      expect(marked(tester), ['0413', '0412']);
      for (final animal in await left(farm)) {
        expect(animal.leftReason, LeftReason.died);
        expect(animal.leftDate, day('2026-12-25'));
      }
    });

    testWidgets('$language: the weight and the price can be left out', (
      tester,
    ) async {
      final farm = await openMarking(tester, language: language);
      await chooseReason(tester, 'sold', language: language);
      await enter(tester, '0412');
      await enter(tester, '');
      await enter(tester, '');
      await type(tester, l10n.fieldTag, '0413');
      await pressText(tester, l10n.leaveSubmit);
      expect(await left(farm), hasLength(2));
      for (final animal in await left(farm)) {
        expect((animal.lastWeighing, animal.salePrice), (null, null));
      }
    });

    testWidgets('$language: a mistake in the number is shown', (tester) async {
      final farm = await openMarking(tester, language: language);
      await chooseReason(tester, 'sold', language: language);
      await pressText(tester, l10n.leaveSubmit);
      expect(find.text(l10n.errorTagEmpty), findsOneWidget);
      await type(tester, l10n.fieldTag, '09');
      expect(find.text(l10n.errorTagEmpty), findsNothing);
      // The next field is not reached with a wrong number.
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      expect(find.text(l10n.errorTagUnknown('09')), findsOneWidget);
      await type(tester, l10n.fieldTag, '0412');
      expect(find.text(l10n.errorTagUnknown('09')), findsNothing);
      expect(find.textContaining('№ 0412 · '), findsOneWidget);
      await type(tester, l10n.fieldSalePrice, '9999999999');
      await pressText(tester, l10n.leaveSubmit);
      expect(find.text(l10n.errorPrice), findsOneWidget);
      expect(fieldText(tester, l10n.fieldTag), '0412');
      expect(await left(farm), isEmpty);
    });

    testWidgets('$language: one that left already is not marked again', (
      tester,
    ) async {
      final farm = await openMarking(
        tester,
        // The last digits are the number of the first one.
        tags: ['1412', '51412'],
        language: language,
      );
      await chooseReason(tester, 'slaughtered', language: language);
      await enter(tester, '1412');
      await enter(tester, '');
      await type(tester, l10n.fieldTag, '1412');
      expect(
        find.descendant(
          of: find.byType(TextField).first,
          matching: find.textContaining(
            l10n.leftOn('slaughtered', '25.12.2026'),
          ),
        ),
        findsOneWidget,
      );
      await pressText(tester, l10n.leaveSubmit);
      expect(await left(farm), hasLength(1));
      expect([for (final animal in await farm.herd) animal.tag], ['51412']);
    });

    testWidgets('$language: one that was not there yet is not marked', (
      tester,
    ) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('0600', sex: Sex.male, born: '2026-12-22');
      await farm.addAnimal(
        '0601',
        sex: Sex.male,
        born: '2025-01-01',
        bought: '2026-12-21',
      );
      await openMarking(tester, farm: farm, language: language);
      await chooseReason(tester, 'died', language: language);
      await chooseDay(tester, '20', ok);
      for (final (tag, reason) in [
        ('0600', l10n.bornOn('22.12.2026')),
        ('0601', '${l10n.importColumn('purchase_date')}: 21.12.2026'),
      ]) {
        await type(tester, l10n.fieldTag, tag);
        expect(find.text('№ $tag · $reason'), findsOneWidget);
        await pressText(tester, l10n.leaveSubmit);
        expect(await left(farm), isEmpty);
      }
      await chooseDay(tester, '21', ok);
      await pressText(tester, l10n.leaveSubmit);
      expect((await left(farm)).single.tag, '0601');
    });
  }

  testWidgets('nothing is asked before the reason is chosen', (tester) async {
    await openMarking(tester);
    expect(find.byType(TextField), findsNothing);
    expect(find.text(l10n.leaveSubmit), findsNothing);
    // Then the cursor is in the field for the number.
    await chooseReason(tester, 'lost');
    expect(tester.testTextInput.isVisible, isTrue);
    await enter(tester, '0412');
    expect(marked(tester), ['0412']);
  });

  testWidgets('a calf without a tag is marked, not its mother', (tester) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('0412/1', noTag: true, born: '2026-12-01');
    await openMarking(tester, farm: farm);
    TextInputType keyboard() =>
        tester.widget<TextField>(field(l10n.fieldTag)).keyboardType;
    // Large digits are better for a sale of many.
    await chooseReason(tester, 'sold');
    expect(keyboard(), TextInputType.number);
    await chooseReason(tester, 'died');
    // The digits of an iPhone have no slash.
    expect(keyboard(), TextInputType.datetime);
    await enter(tester, '0412/1');
    expect((await left(farm)).single.tag, '0412/1');
    expect(keyboard(), TextInputType.number);
  });

  testWidgets('one of several with this number is chosen', (tester) async {
    final farm = await openMarking(tester, tags: ['91234', '81234', '71234']);
    await farm.animals.leave(
      '71234-m',
      date: day('2026-12-01'),
      reason: LeftReason.sold,
    );
    await tester.pumpAndSettle();
    await chooseReason(tester, 'slaughtered');
    await type(tester, l10n.fieldTag, '1234');
    expect(find.text(l10n.scanSeveral), findsOneWidget);
    expect(marked(tester), unorderedEquals(['91234', '81234']));
    await pressText(tester, l10n.leaveSubmit);
    expect(await farm.herd, hasLength(2));
    await press(tester, find.textContaining('№ 81234 · '));
    // The weight is still to be typed.
    expect(await farm.herd, hasLength(2));
    expect(find.text(l10n.scanSeveral), findsNothing);
    await enter(tester, '405');
    expect([for (final animal in await farm.herd) animal.tag], ['91234']);
    expect(marked(tester), ['81234']);

    // Another number forgets the choice.
    await type(tester, l10n.fieldTag, '91234');
    await pressText(tester, l10n.leaveSubmit);
    expect(await farm.herd, isEmpty);
  });

  testWidgets('what is pressed next is seen above the keyboard of an iPhone', (
    tester,
  ) async {
    final farm = await openMarking(tester);
    await chooseReason(tester, 'sold');
    tester.view.viewInsets = const FakeViewPadding(bottom: 420 * 2);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    void expectSeen(Finder finder) {
      final rect = tester.getRect(finder);
      expect(rect.bottom, lessThanOrEqualTo(iPhonePro.height - 420));
      expect(rect.top, greaterThanOrEqualTo(0));
    }

    final button = find.widgetWithText(FilledButton, l10n.leaveSubmit);
    expectSeen(field(l10n.fieldTag));
    // Also when the text about the animal has moved it down.
    tester.testTextInput.enterText('0412');
    await tester.pumpAndSettle();
    expectSeen(field(l10n.fieldTag));
    expectSeen(field(l10n.fieldFirstWeight));
    await tester.tap(field(l10n.fieldFirstWeight));
    await tester.pumpAndSettle();
    expectSeen(field(l10n.fieldFirstWeight));
    expectSeen(button);
    await tester.tap(field(l10n.fieldSalePrice));
    await tester.pumpAndSettle();
    expectSeen(field(l10n.fieldSalePrice));
    expectSeen(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect((await left(farm)).single.tag, '0412');
    // The keyboard is still there for the next number.
    expect(tester.testTextInput.isVisible, isTrue);
    expectSeen(field(l10n.fieldTag));

    // The message about the last one does not catch the next press.
    await chooseReason(tester, 'died');
    for (final tag in ['0413', '0414']) {
      tester.testTextInput.enterText(tag);
      await tester.pumpAndSettle();
      expectSeen(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.text(l10n.doneLeft(tag)), findsOneWidget);
    }
    expect(await left(farm), hasLength(3));
  });

  testWidgets('all with the same number are seen above the keyboard', (
    tester,
  ) async {
    await openMarking(tester, tags: ['91234', '81234']);
    await chooseReason(tester, 'sold');
    tester.view.viewInsets = const FakeViewPadding(bottom: 420 * 2);
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('1234');
    await tester.pumpAndSettle();
    expect(tester.getRect(field(l10n.fieldTag)).top, greaterThanOrEqualTo(0));
    expect(
      tester.getRect(find.byType(AnimalRow).last).bottom,
      lessThanOrEqualTo(iPhonePro.height - 420),
    );
  });

  testWidgets('the weight is seen after the page was loaded again', (
    tester,
  ) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('0412');
    await pumpApp(
      tester,
      farm: farm,
      address: Routes.markLeft,
      overrides: [lateFarm],
    );
    await chooseReason(tester, 'sold');
    tester.view.viewInsets = const FakeViewPadding(bottom: 420 * 2);
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('0412');
    await tester.pumpAndSettle();
    expect(find.textContaining('№ 0412 · Корова · '), findsOneWidget);
    expect(
      tester.getRect(field(l10n.fieldFirstWeight)).bottom,
      lessThanOrEqualTo(iPhonePro.height - 420),
    );
  });

  testWidgets('a mistake is corrected on the card and Back returns here', (
    tester,
  ) async {
    final farm = await openMarking(tester);
    await chooseReason(tester, 'lost');
    await enter(tester, '0412');
    await enter(tester, '0413');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await press(tester, find.textContaining('№ 0412 · '));
    expect(find.byType(AnimalScreen), findsOneWidget);
    await pressText(tester, l10n.animalReturn);
    expect(
      [for (final animal in await farm.herd) animal.tag],
      ['0412', '0414'],
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MarkLeftScreen), findsOneWidget);
    expect(marked(tester), ['0413']);
    expect(find.text(l10n.markedMany(1)), findsOneWidget);
    // It can be marked again.
    await type(tester, l10n.fieldTag, '0412');
    await pressText(tester, l10n.leaveSubmit);
    expect(marked(tester), ['0412', '0413']);
  });

  testWidgets('numbers that were not saved are typed again by themselves', (
    tester,
  ) async {
    await openMarking(tester, farm: _FullPhone());
    await chooseReason(tester, 'sold');
    await type(tester, l10n.fieldTag, '0412');
    await type(tester, l10n.fieldFirstWeight, '405');
    await type(tester, l10n.fieldSalePrice, '350000');
    await pressText(tester, l10n.leaveSubmit);
    expect(tester.takeException(), isStateError);
    expect(find.text(l10n.errorUnknown), findsOneWidget);
    expect(fieldText(tester, l10n.fieldTag), '0412');
    expect(fieldText(tester, l10n.fieldFirstWeight), '405');
    expect(fieldText(tester, l10n.fieldSalePrice), '350000');
    expect(marked(tester), isEmpty);
  });
}
