@Tags(['golden'])
library;

import 'package:app/app.dart';
import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  for (final language in ['ru', 'kk']) {
    final l10n = texts(language);
    // The whole form without scrolling.
    const size = Size(393, 1250);

    testWidgets('one animal in $language', (tester) async {
      await pumpApp(tester, language: language, size: size);
      await openTab(tester, l10n.tabAdd);
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/add_one_$language.png'),
      );
    });

    testWidgets('a calf without a tag in $language', (tester) async {
      final farm = FakeFarm(now: () => noon);
      await farm.addAnimal('0412', weighed: scale('2026-12-01', 512.5));
      await farm.addAnimal('0508', sex: Sex.male);
      for (final (tag, sire) in [('0601', '0508'), ('0602', 'Буран')]) {
        await farm.addAnimal(tag, born: '2026-03-10', sire: sire);
      }
      await pumpApp(tester, farm: farm, language: language, size: size);
      await openTab(tester, l10n.tabAdd);
      await pressText(tester, l10n.fieldTagTemp);
      await type(tester, l10n.fieldMother, '0412');
      await pressText(tester, 'Буран');
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/add_calf_$language.png'),
      );
    });

    testWidgets('a group with mistakes in $language', (tester) async {
      await pumpApp(tester, language: language, size: size);
      await openTab(tester, l10n.tabAdd);
      await pressText(tester, l10n.addMany);
      await pressText(tester, l10n.ageByHand);
      await type(tester, l10n.fieldYears, '2020');
      await pressText(tester, l10n.addManySubmit);
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/add_many_$language.png'),
      );
    });
  }
}
