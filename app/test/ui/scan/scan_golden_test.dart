@Tags(['golden'])
library;

import 'package:app/app.dart';
import 'package:app/ui/scan/scan_button.dart';
import 'package:app/ui/scan/tag_camera.dart';
import 'package:flutter_test/flutter_test.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';
import 'fake_camera.dart';

void main() {
  for (final language in ['ru', 'kk']) {
    testWidgets('the scanner in $language', (tester) async {
      final camera = FakeCamera();
      await pumpApp(
        tester,
        language: language,
        farm: await sampleFarm(),
        overrides: [tagCameraProvider.overrideWithValue(() => camera)],
      );
      await openTab(tester, texts(language).tabHerd);
      await press(tester, find.byType(ScanButton));
      camera.scan('39807112345678');
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MalEsebiApp),
        matchesGoldenFile('goldens/scan_$language.png'),
      );
    });
  }
}
