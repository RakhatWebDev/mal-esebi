@Tags(['golden'])
library;

import 'package:app/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../pump_app.dart';
import '../sample_farm.dart';

void main() {
  for (final language in ['ru', 'kk']) {
    testWidgets('«Вес» in $language', (tester) async {
      final farm = await sampleFarm();
      await farm.weighings.add('0412-f', scale('2026-12-25', 530));
      await farm.weighings.add('0413-f', scale('2026-12-25', 487.5));
      await pumpApp(tester, language: language, farm: farm);
      await openTab(tester, texts(language).tabWeigh);
      await tester.enterText(find.byType(TextField).first, '0601');
      // Without the focus: a blinking cursor would change the image.
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/weigh_$language.png'),
      );
    });
  }
}
