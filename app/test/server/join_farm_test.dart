@Tags(['server'])
library;

import 'package:app/data/remote/auth_client.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/today/today_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/form_actions.dart';
import '../ui/pump_app.dart';
import 'local_server.dart' as server;
import 'phone.dart';

void main() {
  final l10n = texts('ru');
  final today = find.byType(TodayScreen);
  final cow = find.textContaining('${l10n.animalTitle('0412')} · ');

  Phone newPhone(WidgetTester tester) {
    final phone = Phone(tester);
    addTearDown(phone.dispose);
    return phone;
  }

  /// A code or a key in the settings, by the letters that the server uses.
  Finder secret(String pattern) => find.byWidgetPredicate(
    (widget) => widget is Text && RegExp(pattern).hasMatch(widget.data ?? ''),
  );
  final code = secret(r'^[2-9A-HJ-NP-Z]{6}$');
  final key = secret(r'^([2-9A-HJ-NP-Z]{4} ){6}[2-9A-HJ-NP-Z]{2}$');
  String textOf(WidgetTester tester, Finder finder) =>
      tester.widget<Text>(finder).data!;

  /// A message covers the buttons at the bottom for a while.
  Future<void> waitForNoMessage(WidgetTester tester) => waitUntil(
    tester,
    'the message is gone',
    () => find.byType(SnackBar).evaluate().isEmpty,
  );

  /// Puts the farm on the server and returns the code for workers.
  Future<String> createFarm(WidgetTester tester) async {
    await pressText(tester, l10n.startCreate);
    await type(tester, l10n.fieldFarmName, 'Ақжол');
    await type(tester, l10n.fieldMemberName, 'Ерлан');
    await pressText(tester, l10n.startCreate);
    await waitFor(tester, code);
    return textOf(tester, code);
  }

  Future<void> addCow(WidgetTester tester) async {
    await openTab(tester, l10n.tabAdd);
    await type(tester, l10n.fieldTag, '0412');
    await press(tester, bornToday);
    await waitForNoMessage(tester);
    await pressText(tester, l10n.save);
    await waitFor(tester, find.byType(AnimalScreen));
  }

  Future<void> openSettings(WidgetTester tester) async {
    await openTab(tester, l10n.tabToday);
    await press(tester, find.byTooltip(l10n.settingsTitle));
  }

  Future<void> enterCode(WidgetTester tester, String code) async {
    await type(tester, l10n.fieldJoinCode, code);
    await pressText(tester, l10n.joinSubmit);
  }

  /// Weighs the cow from its card.
  Future<void> weigh(WidgetTester tester, String kg) async {
    await openTab(tester, l10n.tabHerd);
    await waitFor(tester, cow);
    await press(tester, cow);
    await type(tester, l10n.fieldKg, kg);
    await waitForNoMessage(tester);
    await pressText(tester, l10n.weighSave);
    await waitFor(tester, find.text(l10n.valueKg(kg)));
  }

  /// Waits until the list of the herd has the cow with this weight.
  Future<void> waitForWeight(WidgetTester tester, String kg) async {
    await openTab(tester, l10n.tabHerd);
    await waitFor(tester, find.textContaining(l10n.valueKg(kg)));
    expect(cow, findsOneWidget);
  }

  testWidgets('the owner and a worker keep one herd', (tester) async {
    final owner = newPhone(tester);
    await owner.open();
    final firstCode = await createFarm(tester);
    await addCow(tester);
    await owner.waitUntilSent();

    final worker = newPhone(tester);
    await worker.open();
    await pressText(tester, l10n.startJoin);
    await type(tester, l10n.fieldMemberName, 'Азамат');
    await enterCode(tester, '000000');
    await waitFor(tester, find.text(l10n.errorJoinCode));
    await enterCode(tester, firstCode.toLowerCase());
    await waitFor(tester, today);
    await weigh(tester, '410,5');
    expect(find.text(l10n.animalDelete), findsNothing);
    await worker.waitUntilSent();

    await owner.open();
    await waitForWeight(tester, '410,5');
    await openSettings(tester);
    await pressText(tester, l10n.memberRemove);
    expect(find.text(l10n.memberRemoveConfirm('Азамат')), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, l10n.memberRemove));
    await waitUntil(
      tester,
      'the worker is out of the farm',
      () => find.text('Азамат').evaluate().isEmpty,
    );
    final secondCode = textOf(tester, code);
    expect(secondCode, isNot(firstCode));

    // What the worker does now is refused and goes when they are back.
    await worker.open();
    await weigh(tester, '415');
    await openTab(tester, l10n.tabToday);
    final refused = find.text(l10n.syncFailed(1));
    await waitFor(tester, refused);
    await press(tester, refused);
    expect(find.text(l10n.settingsRemoved), findsOneWidget);
    await pressText(tester, l10n.startJoin);
    await enterCode(tester, firstCode);
    await waitFor(tester, find.text(l10n.errorJoinCode));
    await enterCode(tester, secondCode);
    await waitFor(tester, today);
    await worker.waitUntilSent();

    await owner.open();
    await waitForWeight(tester, '415');
  });

  testWidgets('a farm that was only on the phone moves to a new phone', (
    tester,
  ) async {
    final lost = newPhone(tester);
    await lost.open();
    await pressText(tester, l10n.startLater);
    await addCow(tester);
    await weigh(tester, '398');
    await openSettings(tester);
    final firstCode = await createFarm(tester);
    await lost.waitUntilSent();
    await waitForNoMessage(tester);
    await pressText(tester, l10n.settingsJoinCodeChange);
    await tester.tap(find.text(l10n.settingsJoinCodeChange).last);
    await waitUntil(
      tester,
      'a new code',
      () => find.text(firstCode).evaluate().isEmpty,
    );
    final secondCode = textOf(tester, code);
    await pressText(tester, l10n.settingsRecoveryKeyCreate);
    await waitFor(tester, key);
    final written = textOf(tester, key);

    final bought = newPhone(tester);
    await bought.open();
    await pressText(tester, l10n.startRestore);
    await type(tester, l10n.settingsRecoveryKey, written);
    await pressText(tester, l10n.startRestore);
    await waitFor(tester, today);
    await waitForWeight(tester, '398');
    await openSettings(tester);
    expect(find.text('Ақжол'), findsOneWidget);
    expect(textOf(tester, code), secondCode);
    // Only the owner has this button.
    expect(find.text(l10n.settingsJoinCodeChange), findsOneWidget);
  });

  testWidgets('a copy of the farm goes on only with that farm', (tester) async {
    final neighbour = newPhone(tester);
    await neighbour.open();
    final otherCode = await createFarm(tester);

    final lost = newPhone(tester);
    await lost.open();
    final itsCode = await createFarm(tester);
    // The settings are open after that.
    await openTab(tester, l10n.tabToday);
    await addCow(tester);
    await lost.waitUntilSent();
    final copy = await lost.copy();
    await weigh(tester, '398');
    await lost.waitUntilSent();
    await openSettings(tester);
    await pressText(tester, l10n.settingsRecoveryKeyCreate);
    await waitFor(tester, key);
    final written = textOf(tester, key);

    final worker = newPhone(tester);
    await worker.open();
    await pressText(tester, l10n.startLater);
    await worker.openCopy(copy);
    await openSettings(tester);
    await pressText(tester, l10n.startJoin);
    await enterCode(tester, otherCode);
    await waitFor(tester, find.text(l10n.errorJoinOther));
    await enterCode(tester, itsCode);
    await waitFor(tester, today);
    await waitForWeight(tester, '398');
    await weigh(tester, '405');
    await worker.waitUntilSent();

    final bought = newPhone(tester);
    await bought.open();
    await pressText(tester, l10n.startLater);
    await bought.openCopy(copy);
    await openSettings(tester);
    await pressText(tester, l10n.startRestore);
    await type(tester, l10n.settingsRecoveryKey, written);
    await pressText(tester, l10n.startRestore);
    await waitFor(tester, today);
    await waitForWeight(tester, '405');
    await openSettings(tester);
    // Only the owner has this button.
    expect(find.text(l10n.settingsJoinCodeChange), findsOneWidget);
  });

  test('a phone that has to stay learns whose code it is', () async {
    final owner = await server.signInAsOwner();
    addTearDown(owner.dispose);
    final worker = await server.signInAsWorker();
    addTearDown(worker.dispose);
    final farm = await server.createFarm(owner);
    final asked = await AuthClient(worker)
        .joinFarm(farm.joinCode!, only: newId());
    expect(asked?.id, farm.id);
    expect(await worker.from('farms').select().eq('id', farm.id), isEmpty);
  });
}
