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
      final farm = await sampleFarm();
      await farm.hay.setBaleKg(400);
      await farm.hay.setStock(6);
      await farm.hay.setFeedingFrom(day('2026-11-01'));
      await farm.hay.setFrostPercent(20);
      await pumpApp(
        tester,
        language: language,
        farm: farm,
        // The whole page.
        size: const Size(393, 1800),
      );
      await openTab(tester, texts(language).tabHay);
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/hay_$language.png'),
      );
    });
  }
}
