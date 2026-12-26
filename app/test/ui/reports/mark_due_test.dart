import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/common/animal_row.dart';
import 'package:app/ui/reports/mark_due_screen.dart';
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
  dynamic noSuchMethod(Invocation invocation) => throw StateError('Disk full');
}

/// «Отметить подряд».
void main() {
  final l10n = texts('ru');

  Future<FakeFarm> openMarking(
    WidgetTester tester, {
    FakeFarm? farm,
    String language = 'ru',
  }) async {
    final data = farm ?? FakeFarm(now: () => noon);
    for (final tag in ['0412', '0413', '0414']) {
      await data.addAnimal(tag);
    }
    await data.addAnimal('0508', sex: Sex.male);
    await pumpApp(tester, farm: data, language: language);
    GoRouter.of(tester.element(find.byType(AppBottomBar))).go(Routes.markDue);
    await tester.pumpAndSettle();
    expect(find.byType(MarkDueScreen), findsOneWidget);
    return data;
  }

  Future<void> chooseMonth(WidgetTester tester, String month) async {
    await press(tester, find.byIcon(Icons.calendar_today_outlined));
    await tester.tap(
      find.descendant(of: find.byType(Dialog), matching: find.text(month)),
    );
    await tester.pumpAndSettle();
  }

  List<String> marked(WidgetTester tester) => [
    for (final row in tester.widgetList<AnimalRow>(find.byType(AnimalRow)))
      row.tag,
  ];

  for (final (language, march, april) in [
    ('ru', 'март 2027', 'апрель 2027'),
    ('kk', 'наурыз 2027', 'сәуір 2027'),
  ]) {
    final l10n = texts(language);

    testWidgets('$language: the month stays, only numbers are typed', (
      tester,
    ) async {
      final farm = await openMarking(tester, language: language);
      await chooseMonth(tester, march);
      for (final tag in ['0412', '0413']) {
        // The cursor waits for the next number.
        expect(tester.testTextInput.isVisible, isTrue);
        tester.testTextInput.enterText(tag);
        await tester.pumpAndSettle();
        await tester.testTextInput.receiveAction(TextInputAction.next);
        await tester.pumpAndSettle();
        expect(find.text(l10n.doneDue(tag, march)), findsOneWidget);
        expect(fieldText(tester, l10n.fieldTag), '');
      }
      await chooseMonth(tester, april);
      await type(tester, l10n.fieldTag, '0414');
      await pressText(tester, l10n.save);

      expect((await farm.animal('0412')).dueDate, day('2027-03-01'));
      expect((await farm.animal('0413')).dueDate, day('2027-03-01'));
      expect((await farm.animal('0414')).dueDate, day('2027-04-01'));
      expect(find.text(l10n.markedMany(3)), findsOneWidget);
      expect(marked(tester), ['0414', '0413', '0412']);
    });

    testWidgets('$language: a mistake in the number is shown', (tester) async {
      final farm = await openMarking(tester, language: language);
      await chooseMonth(tester, march);
      await pressText(tester, l10n.save);
      expect(find.text(l10n.errorTagEmpty), findsOneWidget);
      // Not while it is being typed.
      await type(tester, l10n.fieldTag, '04');
      expect(find.text(l10n.errorTagEmpty), findsNothing);
      expect(find.text(l10n.errorTagUnknown('04')), findsNothing);
      await pressText(tester, l10n.save);
      expect(find.text(l10n.errorTagUnknown('04')), findsOneWidget);
      await type(tester, l10n.fieldTag, '0999');
      expect(find.text(l10n.errorTagUnknown('0999')), findsOneWidget);
      expect([for (final animal in await farm.herd) ?animal.dueDate], isEmpty);
    });
  }

  testWidgets('the month is asked for when it was forgotten', (tester) async {
    final farm = await openMarking(tester);
    await type(tester, l10n.fieldTag, '0412');
    await pressText(tester, l10n.save);
    await pressText(tester, l10n.cancel);
    expect(fieldText(tester, l10n.fieldTag), '0412');
    expect((await farm.animal('0412')).dueDate, isNull);
    await pressText(tester, l10n.save);
    await tester.tap(find.text('март 2027'));
    await tester.pumpAndSettle();
    expect((await farm.animal('0412')).dueDate, day('2027-03-01'));
  });

  testWidgets('a bull is not marked', (tester) async {
    final farm = await openMarking(tester);
    await chooseMonth(tester, 'март 2027');
    await type(tester, l10n.fieldTag, '0508');
    expect(find.textContaining('№ 0508 · Бык'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, l10n.save))
          .onPressed,
      isNull,
    );
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect((await farm.animal('0508')).dueDate, isNull);
  });

  testWidgets('of two bulls none is offered', (tester) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('71234', sex: Sex.male);
    await farm.addAnimal('61234', sex: Sex.male);
    await openMarking(tester, farm: farm);
    await type(tester, l10n.fieldTag, '1234');
    expect(find.text(l10n.scanSeveral), findsNothing);
    expect(find.byType(AnimalRow), findsNothing);
    expect(find.textContaining(' · Бык · '), findsOneWidget);
  });

  testWidgets('the button is seen above the keyboard of an iPhone', (
    tester,
  ) async {
    await openMarking(tester);
    await chooseMonth(tester, 'март 2027');
    tester.view.viewInsets = const FakeViewPadding(bottom: 420 * 2);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    void expectSeen() => expect(
      tester.getRect(find.widgetWithText(FilledButton, l10n.save)).bottom,
      lessThanOrEqualTo(iPhonePro.height - 420),
    );
    expectSeen();
    // Also when the text about the animal has moved it down.
    tester.testTextInput.enterText('0412');
    await tester.pumpAndSettle();
    expectSeen();
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('one of several with this number is chosen', (tester) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('91234');
    await farm.addAnimal('81234');
    await farm.addAnimal('71234', sex: Sex.male);
    await openMarking(tester, farm: farm);
    await chooseMonth(tester, 'март 2027');
    await type(tester, l10n.fieldTag, '1234');
    expect(find.text(l10n.scanSeveral), findsOneWidget);
    expect(marked(tester), unorderedEquals(['91234', '81234']));
    await pressText(tester, l10n.save);
    expect(find.text(l10n.scanSeveral), findsOneWidget);
    await press(tester, find.textContaining('№ 81234 · '));
    expect((await farm.animal('81234')).dueDate, day('2027-03-01'));
    expect((await farm.animal('91234')).dueDate, isNull);
    expect(marked(tester), ['81234']);
  });

  testWidgets('the same one marked again goes to the top', (tester) async {
    final farm = await openMarking(tester);
    await chooseMonth(tester, 'март 2027');
    for (final tag in ['0412', '0413', '0412']) {
      await type(tester, l10n.fieldTag, tag);
      await pressText(tester, l10n.save);
    }
    expect(marked(tester), ['0412', '0413']);
    // One that was deleted meanwhile is not there.
    await farm.animals.delete('0413-f');
    await tester.pumpAndSettle();
    expect(marked(tester), ['0412']);
  });

  testWidgets('a mistake is corrected on the card and Back returns here', (
    tester,
  ) async {
    final farm = await openMarking(tester);
    await chooseMonth(tester, 'март 2027');
    for (final tag in ['0412', '0413']) {
      await type(tester, l10n.fieldTag, tag);
      await pressText(tester, l10n.save);
    }
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await press(tester, find.textContaining('№ 0412 · '));
    expect(find.byType(AnimalScreen), findsOneWidget);
    await pressText(tester, l10n.dueNone);
    expect((await farm.animal('0412')).dueDate, isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(MarkDueScreen), findsOneWidget);
    expect(find.text('март 2027'), findsOneWidget);
    expect(marked(tester), ['0413', '0412']);
    expect(find.text(l10n.markedMany(1)), findsOneWidget);
  });

  testWidgets('a number that was not saved is typed again by itself', (
    tester,
  ) async {
    await openMarking(tester, farm: _FullPhone());
    await chooseMonth(tester, 'март 2027');
    await type(tester, l10n.fieldTag, '0412');
    await pressText(tester, l10n.save);
    expect(tester.takeException(), isStateError);
    expect(find.text(l10n.errorUnknown), findsOneWidget);
    expect(fieldText(tester, l10n.fieldTag), '0412');
    expect(marked(tester), isEmpty);
  });
}
