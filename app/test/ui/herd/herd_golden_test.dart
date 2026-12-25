@Tags(['golden'])
library;

import 'package:app/app.dart';
import 'package:flutter_test/flutter_test.dart';

import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  for (final language in ['ru', 'kk']) {
    testWidgets('«Стадо» in $language', (tester) async {
      await pumpApp(tester, language: language, farm: await sampleFarm());
      await openTab(tester, texts(language).tabHerd);
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/herd_$language.png'),
      );
    });
  }
}
