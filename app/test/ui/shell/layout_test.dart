import 'package:app/data/fakes/fake_farm.dart';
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
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          expect(_smallestFont(tester), greaterThanOrEqualTo(16));
        }
        semantics.dispose();
      }

      final phone = '$language ${size.width}x${size.height}, text x$textScale';
      testWidgets('$phone, no animals', check);
      testWidgets(
        '$phone, a herd',
        (tester) async => check(tester, await sampleFarm()),
      );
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
