import 'package:app/data/services/sync_service.dart';
import 'package:app/ui/common/theme.dart';
import 'package:app/ui/settings/settings_screen.dart';
import 'package:app/ui/shell/sync_badge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../pump_app.dart';

void main() {
  for (final language in ['ru', 'kk']) {
    final l10n = texts(language);
    for (final (status, text, color) in [
      (
        const SyncStatus(phase: SyncPhase.localOnly, pending: 4),
        l10n.syncLocalOnly,
        AppColors.warnSoft,
      ),
      (
        const SyncStatus(phase: SyncPhase.removed),
        l10n.syncLocalOnly,
        AppColors.warnSoft,
      ),
      (
        const SyncStatus(phase: SyncPhase.saved),
        l10n.syncSaved,
        AppColors.accentSoft,
      ),
      (
        const SyncStatus(phase: SyncPhase.offline, pending: 12),
        l10n.syncOffline(12),
        AppColors.warnSoft,
      ),
      (
        const SyncStatus(phase: SyncPhase.sending, pending: 3),
        l10n.syncSending(3),
        AppColors.quiet,
      ),
      (
        const SyncStatus(phase: SyncPhase.saved, failed: 2),
        l10n.syncFailed(2),
        AppColors.dangerSoft,
      ),
    ]) {
      testWidgets('$language, ${status.phase.name}: "$text"', (tester) async {
        final farm = await pumpApp(tester, language: language);
        farm.sync.status = status;
        await tester.pumpAndSettle();
        final badge = find.byType(SyncBadge);
        expect(
          find.descendant(of: badge, matching: find.text(text)),
          findsOneWidget,
        );
        final box = tester.widget<DecoratedBox>(
          find.descendant(of: badge, matching: find.byType(DecoratedBox)),
        );
        expect((box.decoration as ShapeDecoration).color, color);
        expect(
          find.descendant(of: badge, matching: find.byType(TextButton)),
          status.failed > 0 ? findsOneWidget : findsNothing,
        );
      });
    }
  }

  testWidgets('refused changes lead to their list', (tester) async {
    final semantics = tester.ensureSemantics();
    final farm = await pumpApp(tester);
    farm.sync.status = const SyncStatus(phase: SyncPhase.saved, failed: 2);
    await openTab(tester, texts('ru').tabHerd);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await tester.tap(find.byType(SyncBadge));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('no network is not a warning when nothing waits', (tester) async {
    final farm = await pumpApp(tester);
    farm.sync.status = const SyncStatus(phase: SyncPhase.offline);
    await tester.pumpAndSettle();
    final text = tester.widget<Text>(find.text(texts('ru').syncOffline(0)));
    expect(text.style!.color, AppColors.muted);
  });
}
