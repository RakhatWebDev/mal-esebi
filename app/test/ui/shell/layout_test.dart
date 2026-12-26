import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/ui/shell/iphone_browser.dart';
import 'package:app/ui/shell/start_problem.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../pump_app.dart';
import '../sample_farm.dart';

/// Every section in both languages on phones from the smallest up, also with
/// the text enlarged in the phone settings. An overflow fails the test.
void main() {
  for (final language in ['ru', 'kk']) {
    for (final (size, textScale) in [
      (const Size(320, 568), 1.0),
      (const Size(360, 640), 1.0),
      (const Size(360, 640), 2.0),
      (iPhonePro, 1.0),
      (const Size(1280, 800), 1.0),
    ]) {
      Future<void> check(WidgetTester tester, [FakeFarm? farm]) async {
        final semantics = tester.ensureSemantics();
        await pumpApp(
          tester,
          language: language,
          size: size,
          textScale: textScale,
          farm: farm,
        );
        final l10n = texts(language);
        for (final label in [
          l10n.tabToday,
          l10n.tabHerd,
          l10n.tabWeigh,
          l10n.tabAdd,
          l10n.tabHay,
        ]) {
          await openTab(tester, label);
          await _expectReadable(tester);
          expect(cutTexts(tester), isEmpty);
        }
        semantics.dispose();
      }

      final phone = '$language ${size.width}x${size.height}, text x$textScale';
      testWidgets('$phone, no animals', check);
      testWidgets(
        '$phone, a herd',
        (tester) async => check(tester, await sampleFarm()),
      );
      for (final (name, herd) in [
        ('no animals', () async => null),
        ('a herd', sampleFarm),
      ]) {
        testWidgets('$phone, $name in the browser of an iPhone', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          await pumpApp(
            tester,
            language: language,
            size: size,
            textScale: textScale,
            farm: await herd(),
            overrides: [inIphoneBrowserProvider.overrideWithValue(true)],
          );
          await _expectReadable(tester);
          semantics.dispose();
        });
      }
      for (final (name, problem) in [
        ('no storage', const StartProblem.noStorage()),
        ('an old app', const StartProblem.oldApp()),
        ('a slow database', StartProblem.slow(onRetry: () {})),
        (
          'no database',
          StartProblem.failed(error: 'Bad state: ' * 40, onRetry: () {}),
        ),
      ]) {
        testWidgets('$phone, $name', (tester) async {
          final semantics = tester.ensureSemantics();
          await pumpWidgetInApp(
            tester,
            problem,
            language: language,
            size: size,
            textScale: textScale,
          );
          await _expectReadable(tester);
          semantics.dispose();
        });
      }
    }

    testWidgets('$language: labels of the bottom bar are not shrunk', (
      tester,
    ) async {
      await pumpApp(tester, language: language, size: const Size(360, 640));
      final l10n = texts(language);
      for (final label in [
        l10n.tabToday,
        l10n.tabHerd,
        l10n.tabWeigh,
        l10n.tabAdd,
        l10n.tabHay,
      ]) {
        final text = tab(label);
        expect(
          tester.getRect(text).width,
          moreOrLessEquals(tester.getSize(text).width),
          reason: label,
        );
      }
    });
  }
}

Future<void> _expectReadable(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  // On a screen for the whole page. A text that is half under the bottom bar is
  // measured together with the line of the bar, and fails.
  final size = tester.view.physicalSize;
  tester.view.physicalSize = Size(size.width, 4 * size.height);
  await tester.pumpAndSettle();
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  tester.view.physicalSize = size;
  await tester.pumpAndSettle();
  expect(_smallestFont(tester), greaterThanOrEqualTo(16));
}

double _smallestFont(WidgetTester tester) {
  var smallest = double.infinity;
  for (final widget in tester.widgetList<RichText>(find.byType(RichText))) {
    widget.text.visitChildren((span) {
      final size = span.style?.fontSize;
      if (size != null && size < smallest) smallest = size;
      return true;
    });
  }
  return smallest;
}
