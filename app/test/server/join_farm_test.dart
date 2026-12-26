@Tags(['server'])
library;

import 'package:app/ui/today/today_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/form_actions.dart';
import '../ui/pump_app.dart';
import 'phone.dart';

void main() {
  final l10n = texts('ru');
  final today = find.byType(TodayScreen);

  Phone phone() {
    final phone = Phone();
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

  Future<void> createFarm(WidgetTester tester, Phone owner) async {
    await owner.open(tester);
    await pressText(tester, l10n.startCreate);
    await type(tester, l10n.fieldFarmName, 'Ақжол');
    await type(tester, l10n.fieldMemberName, 'Ерлан');
    await pressText(tester, l10n.startCreate);
    await waitFor(tester, code);
  }

  testWidgets('a worker joins the farm, is removed and comes back', (
    tester,
  ) async {
    final owner = phone();
    await createFarm(tester, owner);
    final firstCode = textOf(tester, code);

    final worker = phone();
    await worker.open(tester);
    await pressText(tester, l10n.startJoin);
    await type(tester, l10n.fieldMemberName, 'Азамат');
    await type(tester, l10n.fieldJoinCode, '000000');
    await pressText(tester, l10n.joinSubmit);
    await waitFor(tester, find.text(l10n.errorJoinCode));
    await type(tester, l10n.fieldJoinCode, firstCode.toLowerCase());
    await pressText(tester, l10n.joinSubmit);
    await waitFor(tester, today);
    await press(tester, find.byTooltip(l10n.settingsTitle));
    expect(find.text('Ақжол'), findsOneWidget);
    expect(find.text('Азамат'), findsOneWidget);
    expect(find.text(l10n.settingsJoinCodeChange), findsNothing);

    await owner.open(tester);
    expect(today, findsOneWidget);
    final farm = await owner.farm;
    final secondCode = await owner.auth.removeMember(
      farm.id,
      worker.auth.userId!,
    );

    await worker.open(tester);
    await press(tester, find.byTooltip(l10n.settingsTitle));
    await pressText(tester, l10n.startJoin);
    await type(tester, l10n.fieldJoinCode, firstCode);
    await pressText(tester, l10n.joinSubmit);
    await waitFor(tester, find.text(l10n.errorJoinCode));
    await type(tester, l10n.fieldJoinCode, secondCode);
    await pressText(tester, l10n.joinSubmit);
    await waitFor(tester, today);
    expect((await worker.farm).id, farm.id);
  });

  testWidgets('the owner changes the code and moves to a new phone', (
    tester,
  ) async {
    final lost = phone();
    await createFarm(tester, lost);
    final firstCode = textOf(tester, code);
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

    final bought = phone();
    await bought.open(tester);
    await pressText(tester, l10n.startRestore);
    await type(tester, l10n.settingsRecoveryKey, written);
    await pressText(tester, l10n.startRestore);
    await waitFor(tester, today);
    final farm = await bought.farm;
    expect((farm.name, farm.joinCode), ('Ақжол', secondCode));
    // Only the owner can do this.
    expect(await bought.auth.changeJoinCode(farm.id), isNot(secondCode));
  });
}
