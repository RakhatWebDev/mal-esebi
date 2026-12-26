import 'package:app/data/fakes/fake_farm.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

/// The card, its form and the form for a group with everything filled in. An
/// overflow fails the test.
void main() {
  for (final language in ['ru', 'kk']) {
    for (final (size, textScale) in [
      (const Size(320, 568), 1.0),
      (const Size(360, 640), 2.0),
      (iPhonePro, 1.0),
    ]) {
      testWidgets('$language ${size.width}, text x$textScale', (tester) async {
        final semantics = tester.ensureSemantics();
        final l10n = texts(language);
        Future<void> check() async {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }

        final farm = FakeFarm(now: () => noon);
        final id = await farm.addAnimal('0412', approx: true);
        for (final (date, kg) in [
          ('2026-11-01', 1010.5),
          ('2026-12-01', 1.0),
        ]) {
          await farm.weighings.add(id, scale(date, kg));
        }
        await pumpApp(
          tester,
          farm: farm,
          language: language,
          size: size,
          textScale: textScale,
        );
        await openTab(tester, l10n.tabHerd);
        await press(tester, find.textContaining('№ 0412 · '));
        await check();
        await pressText(tester, l10n.weighSave);
        await check();
        await pressText(tester, l10n.animalEdit);
        await type(tester, l10n.fieldYears, '99');
        await pressText(tester, l10n.save);
        await check();
        await openTab(tester, l10n.tabAdd);
        await pressText(tester, l10n.addMany);
        await pressText(tester, l10n.addManySubmit);
        await check();
        semantics.dispose();
      });
    }
  }
}
