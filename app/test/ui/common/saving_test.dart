import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/settings/groups_card.dart';
import 'package:app/ui/shell/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../form_actions.dart';
import '../full_phone.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

/// When the phone cannot save, buttons without a form of their own say so too.
/// The forms have such a test next to their others.
void main() {
  final l10n = texts('ru');
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  /// Presses [button], then the same one in the question, if there is any.
  Future<void> pressInVain(WidgetTester tester, String button) async {
    await pressText(tester, button);
    final sure = find.widgetWithText(FilledButton, button);
    if (sure.evaluate().isNotEmpty) await press(tester, sure);
    expect(tester.takeException(), isStateError);
    expect(find.text(l10n.errorUnknown), findsOneWidget);
    expect(find.text(l10n.doneDeleted), findsNothing);
    expect(find.text(l10n.doneSaved), findsNothing);
  }

  testWidgets('adding the examples', (tester) async {
    await pumpApp(tester, farm: FullPhone());
    await pressInVain(tester, l10n.emptyAddExamples);
  });

  testWidgets('deleting the examples', (tester) async {
    final farm = FullPhone();
    await farm.addAnimal('1', example: true);
    await pumpApp(tester, farm: farm);
    await pressInVain(tester, l10n.todayExamplesDelete);
  });

  group('on the card of an animal', () {
    Future<void> openCard(WidgetTester tester) async {
      final farm = FullPhone();
      final id = await farm.addAnimal('1');
      await farm.weighingsBefore.add(id, scale('2026-12-01', 512.5));
      await pumpApp(tester, farm: farm);
      await openTab(tester, l10n.tabHerd);
      await press(tester, find.textContaining('№ 1 · '));
    }

    testWidgets('deleting a weight', (tester) async {
      await openCard(tester);
      await pressInVain(tester, l10n.weightDelete);
    });

    testWidgets('deleting the animal', (tester) async {
      await openCard(tester);
      await pressInVain(tester, l10n.animalDelete);
      expect(find.byType(AnimalScreen), findsOneWidget);
    });
  });

  group('in the settings', () {
    Future<void> openSettings(WidgetTester tester) async {
      await pumpApp(tester, farm: FullPhone(), address: Routes.settings);
    }

    testWidgets('the name of the farm', (tester) async {
      await openSettings(tester);
      await type(tester, l10n.fieldFarmName, 'Ақжол');
      await press(tester, find.text(l10n.save).first);
      expect(tester.takeException(), isStateError);
      expect(find.text(l10n.errorUnknown), findsOneWidget);
      expect(fieldText(tester, l10n.fieldFarmName), 'Ақжол');
    });

    testWidgets('the ages of the groups', (tester) async {
      await openSettings(tester);
      await type(tester, l10n.settingsCalfUntil, '10');
      await press(
        tester,
        find.descendant(
          of: find.byType(GroupsCard),
          matching: find.text(l10n.save),
        ),
      );
      expect(tester.takeException(), isStateError);
      expect(find.text(l10n.errorUnknown), findsOneWidget);
      expect(fieldText(tester, l10n.settingsCalfUntil), '10');
    });
  });
}
