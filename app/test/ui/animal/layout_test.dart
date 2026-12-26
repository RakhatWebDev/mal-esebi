import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/ui/herd/herd_filters.dart';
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

      testWidgets('$language ${size.width}, text x$textScale: leaving', (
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

        /// Scrolls the first list of the screen, whose far parts are not there.
        Future<void> scrollTo(Finder target, Finder list, double step) =>
            tester.scrollUntilVisible(
              target,
              step,
              scrollable: find
                  .descendant(of: list, matching: find.byType(Scrollable))
                  .first,
            );

        final farm = FakeFarm(now: () => noon);
        for (final tag in ['91234', '81234', '0508', '0509']) {
          await farm.addAnimal(tag, sex: Sex.male, born: '2025-03-01');
        }
        await farm.addAnimal('0600', born: '2026-12-25', inzh: 'KZL112345678');
        final mutton = await farm.addAnimal('0120', species: Species.sheep);
        await farm.animals.leave(
          mutton,
          date: day('2026-12-01'),
          reason: LeftReason.slaughtered,
          kg: 1010.5,
        );
        await pumpApp(
          tester,
          farm: farm,
          language: language,
          size: size,
          textScale: textScale,
        );
        await openTab(tester, l10n.tabHerd);
        await press(tester, find.textContaining('№ 0508 · '));
        await pressText(tester, l10n.leaveTitle);
        await check();
        await pressText(tester, l10n.leftReason('sold'));
        await type(tester, l10n.fieldFirstWeight, '0');
        await type(tester, l10n.fieldSalePrice, '99999999999');
        await pressText(tester, l10n.leaveSubmit);
        await check();
        await type(tester, l10n.fieldFirstWeight, '1010,5');
        await type(tester, l10n.fieldSalePrice, '2000000000');
        await pressText(tester, l10n.leaveSubmit);
        await check();
        await farm.addAnimal('0508');
        await pressText(tester, l10n.animalReturn);
        await type(tester, l10n.fieldNewTag, '0508');
        await press(
          tester,
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(FilledButton),
          ),
        );
        // The texts that the edge of the dialog cuts would be measured together
        // with what is around the dialog.
        await check(
          contrast: CustomMinimumContrastGuideline(
            finder: find.text(l10n.errorTagTaken('0508')),
          ),
        );
        await pressText(tester, l10n.cancel);

        await openTab(tester, l10n.tabHerd);
        final leftFilter = find.textContaining('${l10n.filterLeft} ');
        final filters = find.byType(HerdFilters);
        await scrollTo(filters, find.byType(CustomScrollView), -100);
        await scrollTo(leftFilter, filters, 100);
        await press(tester, leftFilter);
        await check();
        await pressText(tester, l10n.markMany);
        await check();
        await pressText(tester, l10n.leftReason('sold'));
        await type(tester, l10n.fieldTag, '1234');
        await check();
        await press(tester, find.textContaining('№ 81234 · '));
        await type(tester, l10n.fieldSalePrice, '350000');
        await pressText(tester, l10n.leaveSubmit);
        await type(tester, l10n.fieldTag, '0999');
        await check();

        await openTab(tester, l10n.tabHerd);
        await pressText(tester, l10n.movementTitle);
        await check();
        await press(tester, find.byType(ExpansionTile).at(1));
        await check();
        final previous = find.byTooltip(l10n.monthPrevious);
        await scrollTo(previous, find.byType(CustomScrollView), -100);
        await press(tester, previous);
        await check();
        semantics.dispose();
      });
    }
  }
}
