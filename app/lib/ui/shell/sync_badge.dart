import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/services/sync_service.dart';
import '../../l10n/app_localizations.dart';
import '../common/theme.dart';
import 'router.dart';

final syncStatusProvider = StreamProvider<SyncStatus>(
  (ref) => ref.watch(syncServiceProvider).watchStatus(),
);

/// Says whether the records are safe on the server. Opens the list of changes
/// that the server refused.
class SyncBadge extends ConsumerWidget {
  const SyncBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(syncStatusProvider).value;
    if (status == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    final (text, color, background) = switch (status) {
      SyncStatus(:final failed) when failed > 0 => (
        l10n.syncFailed(failed),
        AppColors.danger,
        AppColors.dangerSoft,
      ),
      SyncStatus(phase: SyncPhase.localOnly || SyncPhase.removed) => (
        l10n.syncLocalOnly,
        AppColors.warn,
        AppColors.warnSoft,
      ),
      SyncStatus(phase: SyncPhase.saved) => (
        l10n.syncSaved,
        AppColors.accent,
        AppColors.accentSoft,
      ),
      SyncStatus(phase: SyncPhase.offline, :final pending) => (
        l10n.syncOffline(pending),
        pending > 0 ? AppColors.warn : AppColors.muted,
        pending > 0 ? AppColors.warnSoft : AppColors.quiet,
      ),
      SyncStatus(phase: SyncPhase.sending, :final pending) => (
        l10n.syncSending(pending),
        AppColors.muted,
        AppColors.quiet,
      ),
    };
    final hasRefused = status.failed > 0;
    final badge = DecoratedBox(
      decoration: ShapeDecoration(
        color: background,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                text,
                style: Theme.of(context).textTheme.labelLarge!
                    .copyWith(color: color),
              ),
            ),
            if (hasRefused) Icon(Icons.chevron_right, size: 20, color: color),
          ],
        ),
      ),
    );
    if (!hasRefused) return badge;
    return TextButton(
      style: TextButton.styleFrom(padding: EdgeInsets.zero),
      onPressed: () => context.go(Routes.settings),
      child: badge,
    );
  }
}
