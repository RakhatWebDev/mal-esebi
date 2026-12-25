import 'dart:ui' show Tristate;

import 'package:app/ui/add/add_screen.dart';
import 'package:app/ui/animal/animal_screen.dart';
import 'package:app/ui/hay/hay_screen.dart';
import 'package:app/ui/herd/herd_screen.dart';
import 'package:app/ui/shell/app_bottom_bar.dart';
import 'package:app/ui/today/today_screen.dart';
import 'package:app/ui/weigh/weigh_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../pump_app.dart';

void main() {
  for (final language in ['ru', 'kk']) {
    testWidgets('$language: the bottom bar opens every section', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final l10n = texts(language);
      await pumpApp(tester, language: language);
      expect(find.byType(TodayScreen), findsOneWidget);
      for (final (label, screen) in [
        (l10n.tabHerd, HerdScreen),
        (l10n.tabWeigh, WeighScreen),
        (l10n.tabAdd, AddScreen),
        (l10n.tabHay, HayScreen),
        (l10n.tabToday, TodayScreen),
      ]) {
        await openTab(tester, label);
        expect(find.byType(screen), findsOneWidget);
        expect(
          tester.getSemantics(tab(label)),
          isSemantics(label: label, isButton: true, isSelected: true),
        );
        expect(
          find.semantics.byPredicate(
            (node) => node.flagsCollection.isSelected == Tristate.isTrue,
          ),
          findsOne,
        );
      }
      semantics.dispose();
    });
  }

  testWidgets('the sections go in the order of the spec', (tester) async {
    await pumpApp(tester);
    final l10n = texts('ru');
    final labels = [
      l10n.tabToday,
      l10n.tabHerd,
      l10n.tabWeigh,
      l10n.tabAdd,
      l10n.tabHay,
    ];
    final centers = [for (final l in labels) tester.getCenter(tab(l)).dx];
    expect(centers, [...centers]..sort());
    expect(centers[2], tester.getCenter(find.byType(AppBottomBar)).dx);
  });

  group('Back', () {
    Future<bool> back(WidgetTester tester) async {
      final handled = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      return handled;
    }

    testWidgets('goes from every section to «Сегодня»', (tester) async {
      final l10n = texts('ru');
      await pumpApp(tester);
      for (final label in [
        l10n.tabHerd,
        l10n.tabWeigh,
        l10n.tabAdd,
        l10n.tabHay,
      ]) {
        await openTab(tester, label);
        expect(await back(tester), isTrue, reason: label);
        expect(find.byType(TodayScreen), findsOneWidget, reason: label);
      }
    });

    testWidgets('closes the app from «Сегодня»', (tester) async {
      await pumpApp(tester);
      expect(await back(tester), isFalse);
    });

    testWidgets('goes from an animal to the herd first', (tester) async {
      await pumpApp(tester);
      await openTab(tester, texts('ru').tabHerd);
      final context = tester.element(find.byType(HerdScreen));
      GoRouter.of(context).go('/herd/a');
      await tester.pumpAndSettle();
      expect(find.byType(AnimalScreen), findsOneWidget);
      expect(await back(tester), isTrue);
      expect(find.byType(HerdScreen), findsOneWidget);
      expect(await back(tester), isTrue);
      expect(find.byType(TodayScreen), findsOneWidget);
    });
  });

  testWidgets('pressing the open section goes back to its start', (
    tester,
  ) async {
    await pumpApp(tester);
    final herd = texts('ru').tabHerd;
    await openTab(tester, herd);
    GoRouter.of(tester.element(find.byType(HerdScreen))).go('/herd/a');
    await tester.pumpAndSettle();
    await openTab(tester, herd);
    expect(find.byType(AnimalScreen), findsNothing);
    expect(find.byType(HerdScreen), findsOneWidget);
  });
}
