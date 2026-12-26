import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/services/sync_service.dart';
import '../../l10n/app_localizations.dart';
import '../shell/router.dart';
import '../shell/sync_badge.dart';
import 'section_card.dart';

/// Whether the owner has taken this person out of the farm.
final isRemovedProvider = Provider<bool>(
  (ref) => ref.watch(syncStatusProvider).value?.phase == SyncPhase.removed,
);

/// Tells a person who was removed where their records are and how to come back.
class RemovedCard extends StatelessWidget {
  const RemovedCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SectionCard(
      title: l10n.settingsRemoved,
      children: [
        Text(l10n.settingsRemovedHint),
        FilledButton(
          onPressed: () => context.push(Routes.joinFarm),
          child: Text(l10n.startJoin, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
