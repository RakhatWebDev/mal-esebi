@Tags(['golden'])
library;

import 'package:app/app.dart';
import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  for (final language in ['ru', 'kk']) {
    final l10n = texts(language);

    testWidgets('the plan of calving and marking in $language', (tester) async {
      final farm = FakeFarm(now: () => noon);
      for (final (i, due) in [
        '2026-11-01',
        '2026-12-01',
        '2027-03-01',
        '2027-03-01',
        '2027-04-01',
      ].indexed) {
        await farm.addAnimal('041$i', due: due, inzh: 'KZL11234567$i');
      }
      await farm.addAnimal('0120', species: Species.sheep, due: '2027-04-01');
      await pumpApp(
        tester,
        language: language,
        farm: farm,
        // The whole plan without scrolling.
        size: const Size(393, 1050),
      );
      Future<void> look(String name) => expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/${name}_$language.png'),
      );

      await openTab(tester, l10n.tabHerd);
      await pressText(tester, '${l10n.filterDue} 6');
      await look('expecting');
      await pressText(tester, l10n.duePlan);
      await pressText(tester, l10n.valueHeads(2));
      await look('calving');
      await pressText(tester, l10n.markMany);
      await pressText(tester, l10n.dueChoose);
      await look('months');
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(OutlinedButton).at(2),
        ),
      );
      await tester.pumpAndSettle();
      await type(tester, l10n.fieldTag, '0412');
      await pressText(tester, l10n.save);
      await type(tester, l10n.fieldTag, '0413');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      await look('mark_due');
    });
  }
}
