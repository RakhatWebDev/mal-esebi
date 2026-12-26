import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/services/sync_service.dart';
import 'package:app/domain/examples.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/settings/settings_screen.dart';
import 'package:app/ui/shell/iphone_browser.dart';
import 'package:flutter_test/flutter_test.dart';

import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  final l10n = texts('ru');

  Future<void> openInSafari(WidgetTester tester, FakeFarm farm) => pumpApp(
    tester,
    farm: farm,
    overrides: [inIphoneBrowserProvider.overrideWithValue(true)],
  );

  void expectNoHint() {
    expect(find.text(l10n.homeScreenTitle), findsNothing);
    expect(find.text(l10n.homeScreenMoveTitle), findsNothing);
  }

  testWidgets('sends to the home screen before the first records', (
    tester,
  ) async {
    await openInSafari(tester, FakeFarm(now: () => noon));
    expect(find.text(l10n.homeScreenTitle), findsOneWidget);
    expect(find.text(l10n.homeScreenHint), findsOneWidget);
    expect(find.text(l10n.emptyTitle), findsOneWidget);
  });

  testWidgets('does not take examples for records', (tester) async {
    final farm = FakeFarm(now: () => noon);
    for (final example in exampleHerd(day('2026-12-25'))) {
      await farm.animals.add(example.animal);
    }
    await openInSafari(tester, farm);
    expect(find.text(l10n.homeScreenTitle), findsOneWidget);
    expect(find.text(l10n.homeScreenMoveTitle), findsNothing);
  });

  testWidgets('tells how to take the records along when there are some', (
    tester,
  ) async {
    final farm = FakeFarm(now: () => noon);
    await farm.addAnimal('1');
    await openInSafari(tester, farm);
    expect(find.text(l10n.homeScreenTitle), findsNothing);
    expect(find.text(l10n.homeScreenMoveTitle), findsOneWidget);
    expect(find.text(l10n.homeScreenMoveHint), findsOneWidget);

    await tester.tap(find.text(l10n.settingsBackup));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('an animal that was sold is a record too', (tester) async {
    final farm = FakeFarm(now: () => noon);
    for (final (tag, example) in [('1', false), ('9001', true)]) {
      final id = await farm.addAnimal(tag, example: example);
      await farm.animals.leave(
        id,
        date: day('2026-12-20'),
        reason: LeftReason.sold,
      );
    }
    await openInSafari(tester, farm);
    expect(find.text(l10n.homeScreenMoveTitle), findsOneWidget);
    await farm.animals.delete('1-f');
    await tester.pumpAndSettle();
    expect(find.text(l10n.homeScreenMoveTitle), findsNothing);
    expect(find.text(l10n.homeScreenTitle), findsOneWidget);
  });

  testWidgets('is not needed when the records are on the server', (
    tester,
  ) async {
    final farm = FakeFarm(now: () => noon);
    farm.sync.status = const SyncStatus(phase: SyncPhase.saved);
    await openInSafari(tester, farm);
    expectNoHint();
  });

  testWidgets('is not shown anywhere else', (tester) async {
    await pumpApp(tester);
    expectNoHint();
  });
}
