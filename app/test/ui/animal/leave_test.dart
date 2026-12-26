import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/services/sync_service.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/animal/choice.dart';
import 'package:app/ui/animal/due_card.dart';
import 'package:app/ui/animal/leave_card.dart';
import 'package:app/ui/animal/leave_form.dart';
import 'package:app/ui/animal/leave_screen.dart';
import 'package:app/ui/common/animal_row.dart';
import 'package:app/ui/shell/app_bottom_bar.dart';
import 'package:app/ui/shell/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

FarmMember _member(String id, MemberRole role, {String? name}) => FarmMember(
  farmId: 'farm',
  userId: id,
  role: role,
  displayName: name,
  createdAt: noon,
);

/// «Выбытие» of one animal, on its card.
void main() {
  final l10n = texts('ru');

  Future<FakeFarm> openCard(
    WidgetTester tester, {
    FakeFarm? farm,
    String id = '0508-m',
    String language = 'ru',
  }) async {
    final data = farm ?? FakeFarm(now: () => noon);
    if (farm == null) {
      await data.addAnimal('0508', sex: Sex.male, born: '2025-03-01');
    }
    await pumpApp(tester, farm: data, language: language);
    GoRouter.of(tester.element(find.byType(AppBottomBar)))
        .go(Routes.animal(id));
    await tester.pumpAndSettle();
    expect(find.byType(AnimalScreen), findsOneWidget);
    return data;
  }

  Finder reason(String name) =>
      find.descendant(of: find.byType(LeaveScreen), matching: find.text(name));

  for (final (language, sold, price, returned) in [
    (
      'ru',
      'Продано 25.12.2026',
      'Цена: 350\u00a0000\u00a0₸',
      '№ 0508 снова в стаде',
    ),
    (
      'kk',
      '25.12.2026 сатылды',
      'Бағасы: 350\u00a0000\u00a0₸',
      '№ 0508 табынға қайтарылды',
    ),
  ]) {
    final l10n = texts(language);

    testWidgets('$language: is sold and brought back', (tester) async {
      final farm = await openCard(tester, language: language);
      expect(find.byType(LeaveCard), findsNothing);
      await pressText(tester, l10n.leaveTitle);
      await press(tester, reason(l10n.leftReason('sold')));
      await type(tester, l10n.fieldFirstWeight, '412,5');
      await type(tester, l10n.fieldSalePrice, '350000');
      await pressText(tester, l10n.leaveSubmit);

      expect(find.byType(LeaveScreen), findsNothing);
      expect(find.text(l10n.doneLeft('0508')), findsOneWidget);
      // It is seen without scrolling.
      expect(find.text(sold).hitTestable(), findsOneWidget);
      expect(find.text(price), findsOneWidget);
      expect(await farm.herd, isEmpty);
      final gone = (await now(farm.animals.watchLeft())).single;
      expect(gone.leftReason, LeftReason.sold);
      expect(gone.leftDate, day('2026-12-25'));
      expect(gone.salePrice, 350000);
      expect(gone.lastWeighing!.kg, 412.5);
      expect(gone.lastWeighing!.date, day('2026-12-25'));
      expect(gone.lastWeighing!.source, WeighingSource.scale);

      await pressText(tester, l10n.animalReturn);
      expect(find.text(returned), findsOneWidget);
      expect(find.byType(LeaveCard), findsNothing);
      final back = await farm.animal('0508');
      expect(
        (back.leftDate, back.leftReason, back.salePrice),
        (null, null, null),
      );
    });

    testWidgets('$language: every reason asks only for what it needs', (
      tester,
    ) async {
      await openCard(tester, language: language);
      await pressText(tester, l10n.leaveTitle);
      // Nothing is chosen for the person.
      expect(find.text(l10n.leaveSubmit), findsNothing);
      expect(find.text(l10n.fieldDate), findsNothing);
      for (final (code, hasKg, hasPrice) in [
        ('sold', true, true),
        ('slaughtered', true, false),
        ('died', false, false),
        ('lost', false, false),
      ]) {
        await press(tester, reason(l10n.leftReason(code)));
        expect(find.text(l10n.fieldDate), findsOneWidget, reason: code);
        expect(
          find.text(l10n.fieldFirstWeight),
          hasKg ? findsOneWidget : findsNothing,
          reason: code,
        );
        expect(
          find.text(l10n.fieldSalePrice),
          hasPrice ? findsOneWidget : findsNothing,
          reason: code,
        );
        expect(find.text(l10n.leaveSubmit), findsOneWidget, reason: code);
      }
    });

    testWidgets('$language: wrong numbers are not saved', (tester) async {
      final farm = await openCard(tester, language: language);
      await pressText(tester, l10n.leaveTitle);
      await press(tester, reason(l10n.leftReason('sold')));
      await type(tester, l10n.fieldFirstWeight, '0');
      await type(tester, l10n.fieldSalePrice, '99999999999');
      await pressText(tester, l10n.leaveSubmit);
      expect(find.text(l10n.errorKg), findsOneWidget);
      expect(find.text(l10n.errorPrice), findsOneWidget);
      await type(tester, l10n.fieldFirstWeight, '');
      expect(find.text(l10n.errorKg), findsNothing);
      await pressText(tester, l10n.leaveSubmit);
      expect(find.text(l10n.errorKg), findsNothing);
      expect(find.text(l10n.errorPrice), findsOneWidget);
      expect(await farm.herd, hasLength(1));

      // What does not belong to the reason does not stop it.
      await press(tester, reason(l10n.leftReason('died')));
      await pressText(tester, l10n.leaveSubmit);
      final gone = (await now(farm.animals.watchLeft())).single;
      expect(gone.leftReason, LeftReason.died);
      expect((gone.salePrice, gone.lastWeighing), (null, null));
    });

    testWidgets('$language: a new number is asked when the old one is taken', (
      tester,
    ) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('0508', sex: Sex.male);
      await farm.animals.leave(
        '0508-m',
        date: day('2026-12-20'),
        reason: LeftReason.lost,
      );
      await farm.addAnimal('0508');
      await farm.addAnimal('0509');
      await openCard(tester, farm: farm, language: language);
      await pressText(tester, l10n.animalReturn);
      expect(find.text(l10n.animalReturnTag('0508')), findsOneWidget);
      final submit = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(FilledButton),
      );
      await press(tester, submit);
      expect(find.text(l10n.errorTagEmpty), findsOneWidget);
      await type(tester, l10n.fieldNewTag, '0509');
      expect(find.text(l10n.errorTagEmpty), findsNothing);
      await press(tester, submit);
      expect(find.text(l10n.errorTagTaken('0509')), findsOneWidget);
      await type(tester, l10n.fieldNewTag, ' 0510 ');
      await press(tester, submit);
      expect(find.byType(Dialog), findsNothing);
      expect(find.text(l10n.doneReturned('0510')), findsOneWidget);
      expect((await farm.animal('0510')).id, '0508-m');
      expect((await farm.animal('0510')).oldTags, ['0508']);
      expect(await farm.herd, hasLength(3));
    });

    testWidgets('$language: tells who changed the card last', (tester) async {
      final farm = FakeFarm(now: () => noon)
        ..members = [
          _member('a', MemberRole.worker, name: 'Азамат'),
          _member('b', MemberRole.worker),
        ];
      await farm.addAnimal('0508', sex: Sex.male);
      await farm.animals.leave(
        '0508-m',
        date: day('2026-12-20'),
        reason: LeftReason.sold,
      );
      final animal = (await now(farm.animals.watchAnimal('0508-m')))!;
      await openCard(tester, farm: farm, language: language);
      final line = find.textContaining(l10n.animalChangedBy(''));
      // The phone does not know itself.
      expect(line, findsNothing);
      for (final (user, name) in [
        ('a', 'Азамат'),
        ('b', l10n.memberRole('worker')),
      ]) {
        farm.receive(animal.copyWith(updatedBy: user));
        await tester.pumpAndSettle();
        expect(tester.widget<Text>(line).data, l10n.animalChangedBy(name));
      }
      farm.receive(animal.copyWith(updatedBy: 'removed'));
      await tester.pumpAndSettle();
      expect(line, findsNothing);
    });
  }

  testWidgets('a new temporary number can have a slash', (tester) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('0412/1', noTag: true, born: '2026-12-01');
    await farm.animals.leave(
      '0412/1-f',
      date: day('2026-12-20'),
      reason: LeftReason.lost,
    );
    await farm.addAnimal('0412/1', sex: Sex.male, noTag: true);
    await openCard(tester, farm: farm, id: '0412/1-f');
    await pressText(tester, l10n.animalReturn);
    expect(
      tester.widget<TextField>(field(l10n.fieldNewTag)).keyboardType,
      TextInputType.datetime,
    );
    await type(tester, l10n.fieldNewTag, '0412/2');
    await press(
      tester,
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(FilledButton),
      ),
    );
    expect((await farm.animal('0412/2')).tagTemp, isTrue);
  });

  testWidgets('cancelling the new number leaves everything as it was', (
    tester,
  ) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('0508', sex: Sex.male);
    await farm.animals.leave(
      '0508-m',
      date: day('2026-12-20'),
      reason: LeftReason.sold,
    );
    await farm.addAnimal('0508');
    await openCard(tester, farm: farm);
    await pressText(tester, l10n.animalReturn);
    await pressText(tester, l10n.cancel);
    expect(find.byType(LeaveCard), findsOneWidget);
    expect(await now(farm.animals.watchLeft()), hasLength(1));
    // The button works again.
    await pressText(tester, l10n.animalReturn);
    expect(find.byType(Dialog), findsOneWidget);
  });

  for (final (name, born, approx, bought, first) in [
    ('birth', '2026-12-10', false, null, '2026-12-10'),
    ('purchase', '2025-01-01', false, '2026-12-12', '2026-12-12'),
    ('a guessed birth does not limit it', '2026-12-10', true, null, null),
    ('an unknown birth does not limit it', null, false, null, null),
  ]) {
    testWidgets('the day: $name', (tester) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal(
        '0508',
        sex: Sex.male,
        born: born,
        approx: approx,
        bought: bought,
      );
      await openCard(tester, farm: farm);
      await pressText(tester, l10n.leaveTitle);
      await press(tester, reason(l10n.leftReason('died')));
      await press(tester, find.byIcon(Icons.calendar_today_outlined));
      final calendar = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(calendar.firstDate, switch (first) {
        final day? => DateTime.parse(day),
        null => predicate<DateTime>((day) => day.year < 2000),
      });
      expect(calendar.lastDate, DateTime(2026, 12, 25));
      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ОК'));
      await tester.pumpAndSettle();
      await pressText(tester, l10n.leaveSubmit);
      expect(find.text('Пало 15.12.2026'), findsOneWidget);
    });
  }

  testWidgets('a mistake is corrected without a second weight', (tester) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('0508', sex: Sex.male);
    await farm.animals.leave(
      '0508-m',
      date: day('2026-12-20'),
      reason: LeftReason.sold,
      salePrice: 350000,
      kg: 412,
    );
    await openCard(tester, farm: farm);
    final correct = '${l10n.animalEdit}: ${l10n.leaveTitle}';
    await pressText(tester, correct);
    expect(find.text('20.12.2026'), findsOneWidget);
    expect(find.text(l10n.fieldFirstWeight), findsNothing);
    expect(fieldText(tester, l10n.fieldSalePrice), '350000');
    await type(tester, l10n.fieldSalePrice, '360000');
    await pressText(tester, l10n.save);
    expect(find.text(l10n.doneSaved), findsOneWidget);
    final gone = (await now(farm.animals.watchLeft())).single;
    expect(gone.salePrice, 360000);
    expect(gone.leftDate, day('2026-12-20'));
    expect(await now(farm.weighings.watchHistory('0508-m')), hasLength(1));

    // The price goes away together with its reason.
    await pressText(tester, correct);
    await press(tester, reason(l10n.leftReason('slaughtered')));
    await pressText(tester, l10n.save);
    expect(find.text('Забито 20.12.2026'), findsOneWidget);
    expect(find.textContaining('Цена:'), findsNothing);
  });

  testWidgets('a worker marks and brings back, but does not delete', (
    tester,
  ) async {
    final farm = FakeFarm(now: () => noon)
      ..membership.signIn(MemberRole.worker)
      ..sync.status = const SyncStatus(phase: SyncPhase.saved);
    await farm.addAnimal('0508', sex: Sex.male);
    await openCard(tester, farm: farm);
    await pressText(tester, l10n.leaveTitle);
    await press(tester, reason(l10n.leftReason('lost')));
    await pressText(tester, l10n.leaveSubmit);
    expect(find.text('Потерялось 25.12.2026'), findsOneWidget);
    expect(find.text(l10n.animalDelete), findsNothing);
    await pressText(tester, l10n.animalReturn);
    expect(await farm.herd, hasLength(1));
  });

  testWidgets('the age stops, and a forgotten weight is of the last day', (
    tester,
  ) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal(
      '0508',
      sex: Sex.male,
      born: '2025-07-01',
      weighed: scale('2026-06-01', 250),
    );
    await farm.addAnimal('0412', due: '2026-12-01');
    for (final id in ['0508-m', '0412-f']) {
      await farm.animals.leave(
        id,
        date: day('2026-06-20'),
        reason: LeftReason.sold,
      );
    }
    await openCard(tester, farm: farm);
    // It would be a steer of 1 year and 5 months today.
    expect(find.textContaining('Телёнок · '), findsOneWidget);
    expect(find.text('11 мес'), findsOneWidget);
    expect(find.text(l10n.leaveTitle), findsNothing);
    await type(tester, l10n.fieldKg, '260');
    await pressText(tester, l10n.weighSave);
    final history = await now(farm.weighings.watchHistory('0508-m'));
    expect(history.first.date, day('2026-06-20'));

    GoRouter.of(tester.element(find.byType(AppBottomBar)))
        .go(Routes.animal('0412-f'));
    await tester.pumpAndSettle();
    expect(find.byType(LeaveCard), findsOneWidget);
    expect(find.byType(DueCard), findsNothing);
  });

  testWidgets('the key of the keyboard goes from the weight to the price', (
    tester,
  ) async {
    final farm = await openCard(tester);
    await pressText(tester, l10n.leaveTitle);
    await press(tester, reason(l10n.leftReason('sold')));
    await tester.tap(field(l10n.fieldFirstWeight));
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('412');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('350000');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    final gone = (await now(farm.animals.watchLeft())).single;
    expect((gone.lastWeighing!.kg, gone.salePrice), (412, 350000));
  });

  testWidgets('a screen reader tells which reason is chosen', (tester) async {
    final semantics = tester.ensureSemantics();
    await openCard(tester);
    await pressText(tester, l10n.leaveTitle);
    await press(tester, reason(l10n.leftReason('died')));
    for (final (code, chosen) in [('died', true), ('sold', false)]) {
      expect(
        tester.getSemantics(reason(l10n.leftReason(code))),
        isSemantics(isChecked: chosen),
        reason: code,
      );
    }
    expect(find.byType(Choice<LeftReason?>), findsNWidgets(2));
    semantics.dispose();
  });

  test('since when an animal can have left', () {
    CalendarDate? earliest({
      String? birth,
      bool approx = false,
      String? purchase,
    }) => earliestLeaving(
      birth: birth == null ? null : day(birth),
      birthApprox: approx,
      purchase: purchase == null ? null : day(purchase),
    );
    expect(earliest(), isNull);
    expect(earliest(birth: '2026-01-01'), day('2026-01-01'));
    expect(earliest(birth: '2026-01-01', approx: true), isNull);
    expect(
      earliest(birth: '2026-01-01', approx: true, purchase: '2026-02-01'),
      day('2026-02-01'),
    );
  });

  // Rows of the herd open the same card.
  testWidgets('one that left is opened from the list and comes back there', (
    tester,
  ) async {
    final farm = await openCard(tester);
    await farm.animals.leave(
      '0508-m',
      date: day('2026-12-20'),
      reason: LeftReason.sold,
    );
    await tester.pumpAndSettle();
    await openTab(tester, l10n.tabHerd);
    await press(tester, find.text('${l10n.filterLeft} 1'));
    await press(tester, find.byType(AnimalRow));
    expect(find.byType(LeaveCard), findsOneWidget);
    await pressText(tester, l10n.animalBackToHerd);
    expect(find.byType(AnimalRow), findsOneWidget);
  });
}
