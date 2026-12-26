import 'package:app/domain/models/models.dart';
import 'package:app/ui/scan/scan_button.dart';
import 'package:app/ui/scan/tag_camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';
import '../sample_farm.dart';
import 'fake_camera.dart';

/// The scanner with everything it can show. An overflow fails the test.
void main() {
  for (final language in ['ru', 'kk']) {
    for (final (size, textScale) in [
      (const Size(320, 568), 1.0),
      (const Size(360, 640), 2.0),
      (iPhonePro, 1.0),
      // On its side.
      (const Size(800, 360), 1.0),
    ]) {
      testWidgets('$language ${size.width}, text x$textScale', (tester) async {
        final semantics = tester.ensureSemantics();
        final l10n = texts(language);
        Future<void> check() async {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }

        var camera = FakeCamera();
        final farm = await sampleFarm();
        await farm.addAnimal('0998', inzh: 'KZL112345678');
        await farm.addAnimal('0999', sex: Sex.male, inzh: 'KZL112345678');
        await pumpApp(
          tester,
          farm: farm,
          language: language,
          size: size,
          textScale: textScale,
          overrides: [tagCameraProvider.overrideWithValue(() => camera)],
        );
        await openTab(tester, l10n.tabHerd);
        await type(tester, l10n.herdSearch, '0998');
        await check();
        await press(tester, find.byType(ScanButton));
        if (textScale == 1) {
          expect(find.text(l10n.scanLight).hitTestable(), findsOneWidget);
          expect(field(l10n.scanByHand).hitTestable(), findsOneWidget);
        }
        await check();
        await pressText(tester, l10n.scanLight);
        await check();
        camera.scan('39807112345678');
        await tester.pumpAndSettle();
        // The answer is on the screen without scrolling.
        expect(find.text(l10n.scanSeveral).hitTestable(), findsOneWidget);
        await check();
        // The list waits for an answer.
        await type(tester, l10n.scanByHand, '');
        camera.scan('39807187654321');
        await tester.pumpAndSettle();
        expect(find.text(l10n.scanNotFound).hitTestable(), findsOneWidget);
        await check();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        camera = FakeCamera(result: CameraState.noAccess);
        await openTab(tester, l10n.tabAdd);
        await press(tester, find.byType(ScanButton));
        expect(find.text(l10n.cameraNoAccess), findsOneWidget);
        await check();
        semantics.dispose();
      });
    }
  }

  testWidgets('a screen reader tells the button from the field', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final l10n = texts('ru');
    await pumpApp(tester, farm: await sampleFarm());
    await openTab(tester, l10n.tabHerd);
    expect(
      tester.getSemantics(field(l10n.herdSearch)),
      isSemantics(
        label: '${l10n.herdSearch}\n${l10n.herdSearchHint}',
        isTextField: true,
        isButton: false,
      ),
    );
    expect(
      tester.getSemantics(find.byType(ScanButton)),
      isSemantics(tooltip: l10n.scanTitle, isButton: true, isTextField: false),
    );
    semantics.dispose();
  });
}
