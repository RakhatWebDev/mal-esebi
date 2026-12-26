@Tags(['golden'])
library;

import 'package:app/app.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../form_actions.dart';
import '../pump_app.dart';

void main() {
  for (final language in ['ru', 'kk']) {
    final l10n = texts(language);
    // The whole form without scrolling.
    const size = Size(393, 1000);

    testWidgets('one animal in $language', (tester) async {
      await pumpApp(tester, language: language, size: size);
      await openTab(tester, l10n.tabAdd);
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/add_one_$language.png'),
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
