import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/domain/models/models.dart';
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

      testWidgets('$language ${size.width}, text x$textScale: calving', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final l10n = texts(language);
        Future<void> check({
          AccessibilityGuideline contrast = textContrastGuideline,
        }) async {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(contrast));
        }

        final farm = FakeFarm(now: () => noon);
        await farm.addAnimal('0412', due: '2026-09-01', inzh: 'KZL112345678');
        await farm.addAnimal('0412/1', born: '2026-09-10', noTag: true);
        await farm.addAnimal(
          '0508',
          sex: Sex.male,
          born: '2026-01-10',
          sire: 'Буран',
          bought: '2026-05-01',
        );
        await farm.addAnimal('0601', born: '2026-03-10', sire: 'Барон Второй');
        await pumpApp(
          tester,
          farm: farm,
          language: language,
          size: size,
          textScale: textScale,
        );
        await check();
        await openTab(tester, l10n.tabAdd);
        await pressText(tester, l10n.fieldTagTemp);
        await type(tester, l10n.fieldMother, '0412');
        await check();
        await pressText(tester, 'Барон Второй');
        await type(tester, l10n.fieldSireNo, '12345');
        await check();

        await openTab(tester, l10n.tabHerd);
        await press(tester, find.textContaining('${l10n.filterNoTag} '));
        await check();
        await press(tester, find.textContaining('№ 0412/1 · '));
        await check();
        await pressText(tester, l10n.tagPlaced);
        await pressText(tester, l10n.save);
        await check();

        await openTab(tester, l10n.tabHerd);
        await press(tester, find.textContaining('${l10n.filterDue} '));
        await check();
        await press(tester, find.textContaining('№ 0412 · '));
        await tester.ensureVisible(find.text(l10n.dueNone));
        await tester.pumpAndSettle();
        await check();
        await openTab(tester, l10n.tabHerd);
        await pressText(tester, l10n.duePlan);
        await press(tester, find.byType(ExpansionTile));
        await check();
        await tester.ensureVisible(find.text(l10n.shareTable));
        await tester.pumpAndSettle();
        await check();
        await pressText(tester, l10n.markMany);
        await type(tester, l10n.fieldTag, '0999');
        await check();
        await pressText(tester, l10n.dueChoose);
        // The contrast of a month that the edge of the dialog cuts would be
        // measured together with what is around the dialog.
        await check(
          contrast: CustomMinimumContrastGuideline(
            finder: find
                .descendant(
                  of: find.byType(Dialog),
                  matching: find.byType(Text),
                )
                .at(1),
          ),
        );
        await press(tester, find.byType(OutlinedButton).last);
        await type(tester, l10n.fieldTag, '0412');
        await pressText(tester, l10n.save);
        await check();
        semantics.dispose();
      });
    }
  }
}
