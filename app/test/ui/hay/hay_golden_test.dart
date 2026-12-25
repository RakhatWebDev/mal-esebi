@Tags(['golden'])
library;

import 'package:app/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  for (final language in ['ru', 'kk']) {
    testWidgets('«Сено» in $language', (tester) async {
      await pumpApp(
        tester,
        language: language,
        farm: await sampleFarm(),
        // The whole page.
        size: const Size(393, 1180),
      );
      await openTab(tester, texts(language).tabHay);
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/hay_$language.png'),
      );
    });
  }
}
