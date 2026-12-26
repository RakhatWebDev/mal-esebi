import 'package:app/domain/models/models.dart';
import 'package:app/ui/animal/leave_screen.dart';
import 'package:app/ui/animal/tag_screen.dart';
import 'package:app/ui/common/labeled_field.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  final l10n = texts('ru');

  // The page in Safari on an iPhone, and what the keyboard leaves of it.
  const page = Size(402, 714);
  const left = 404.0;

  /// Puts the cursor into every field of the form on the screen.
  Future<void> expectSeen(WidgetTester tester, String button) async {
    final fields = [
      for (final it in tester.widgetList<LabeledField>(
        find.byType(LabeledField),
      ))
        if (field(it.label).evaluate().isNotEmpty) it.label,
    ];
    expect(fields, isNotEmpty);
    for (final name in fields) {
      FocusManager.instance.primaryFocus?.unfocus();
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      await tester.showKeyboard(field(name));
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding(
        bottom: (page.height - left) * 2,
      );
      await tester.pumpAndSettle();
      final typed = tester.getRect(field(name));
      expect(typed.top, greaterThanOrEqualTo(0), reason: name);
      expect(
        tester.getRect(find.widgetWithText(FilledButton, button).last).bottom,
        // Not so close to the digits that a thumb in a glove hits them.
        lessThan(left - 8),
        reason: name,
      );
    }
  }

  Future<void> open(
    WidgetTester tester,
    String tag,
    Widget Function(Animal animal) screen,
  ) async {
    final farm = await sampleFarm();
    await farm.addAnimal('0412/26-1', noTag: true);
    await pumpApp(tester, farm: farm, size: page);
    final animal = await farm.animal(tag);
    Navigator.of(tester.element(find.byType(Scaffold).last))
        .push(MaterialPageRoute<void>(builder: (_) => screen(animal)));
    await tester.pumpAndSettle();
  }

  group('the button is seen while a number is typed', () {
    testWidgets('on the card of an animal', (tester) async {
      final farm = await sampleFarm();
      final id = (await farm.animal('0412')).id;
      await pumpApp(tester, farm: farm, size: page, address: '/herd/$id');
      await expectSeen(tester, l10n.weighSave);
    });

    testWidgets('of the first tag', (tester) async {
      await open(tester, '0412/26-1', TagScreen.new);
      await expectSeen(tester, l10n.save);
    });

    testWidgets('of another tag', (tester) async {
      await open(tester, '0412', TagScreen.new);
      await expectSeen(tester, l10n.save);
    });

    for (final reason in [LeftReason.sold, LeftReason.slaughtered]) {
      testWidgets('of an animal that was ${reason.code}', (tester) async {
        await open(tester, '0412', LeaveScreen.new);
        await tester.tap(find.text(l10n.leftReason(reason.code)));
        await tester.pumpAndSettle();
        await expectSeen(tester, l10n.leaveSubmit);
      });
    }
  });
}
