import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/leave_screen.dart';
import 'package:app/ui/shell/keyboard_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  final l10n = texts('ru');

  // An app from the Home Screen of an iPhone, what the digits with the bar over
  // them leave of the page, and what Safari tells when it forgets the bar.
  const page = Size(402, 812);
  const left = 442.0;
  const told = 510.0;

  /// Safari tells that [height] of the page is not covered.
  Future<void> tell(WidgetTester tester, double height) async {
    tester.view.viewInsets = FakeViewPadding(
      bottom: (page.height - height) * 2,
    );
    await tester.pumpAndSettle();
  }

  Future<void> pump(WidgetTester tester, {bool forgetsBar = true}) async =>
      pumpApp(
        tester,
        farm: await sampleFarm(),
        size: page,
        overrides: [forgetsKeyboardBarProvider.overrideWithValue(forgetsBar)],
      );

  group('the page', () {
    double end(WidgetTester tester) =>
        tester.getRect(find.byType(CustomScrollView).last).bottom;

    testWidgets('does not go under the bar', (tester) async {
      await pump(tester);
      await tell(tester, left);
      await tell(tester, told);
      expect(end(tester), left);
    });

    testWidgets('makes room for a higher keyboard', (tester) async {
      await pump(tester);
      await tell(tester, told);
      await tell(tester, left);
      expect(end(tester), left);
    });

    testWidgets('is whole when the keyboard has closed', (tester) async {
      await pump(tester);
      await tell(tester, left);
      await tell(tester, page.height);
      expect(end(tester), page.height);

      await tell(tester, told);
      expect(end(tester), told);
    });

    testWidgets('of a turned phone has another keyboard', (tester) async {
      await pump(tester);
      await tell(tester, left);
      tester.view
        ..physicalSize = page.flipped * 2
        ..viewInsets = const FakeViewPadding(bottom: 200 * 2);
      await tester.pumpAndSettle();
      expect(end(tester), page.width - 200);
    });

    testWidgets('follows the keyboard elsewhere', (tester) async {
      await pump(tester, forgetsBar: false);
      await tell(tester, left);
      await tell(tester, told);
      expect(end(tester), told);
    });
  });

  testWidgets('the button that saves is not under the bar', (tester) async {
    final farm = await sampleFarm();
    await pumpApp(
      tester,
      farm: farm,
      size: page,
      overrides: [forgetsKeyboardBarProvider.overrideWithValue(true)],
    );
    final animal = await farm.animal('0412');
    Navigator.of(tester.element(find.byType(Scaffold).last))
        .push(MaterialPageRoute<void>(builder: (_) => LeaveScreen(animal)));
    await tester.pumpAndSettle();
    await pressText(tester, l10n.leftReason(LeftReason.sold.code));
    await tester.showKeyboard(field(l10n.fieldFirstWeight));
    await tell(tester, left);
    await tell(tester, told);

    final button = find.widgetWithText(FilledButton, l10n.leaveSubmit);
    expect(tester.getRect(button).bottom, lessThan(left - 8));
  });

  testWidgets('a field for digits is seen after one for letters', (
    tester,
  ) async {
    await pump(tester);
    await openTab(tester, l10n.tabAdd);
    await tester.ensureVisible(field(l10n.fieldInzh));
    await tester.pumpAndSettle();
    await tester.showKeyboard(field(l10n.fieldInzh));
    // With the words that the keyboard offers.
    const left = 398.0;
    await tell(tester, left);
    await tester.showKeyboard(field(l10n.fieldFirstWeight));
    await tell(tester, 442);

    final weight = tester.getRect(field(l10n.fieldFirstWeight));
    expect(weight.top, greaterThan(0));
    expect(weight.bottom, lessThan(left));
  });
}
