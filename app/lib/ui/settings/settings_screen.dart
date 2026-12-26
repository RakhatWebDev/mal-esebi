import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../l10n/app_localizations.dart';
import '../common/farm_data.dart';
import '../shell/app_page.dart';
import 'export_cards.dart';
import 'failed_card.dart';
import 'farm_card.dart';
import 'groups_card.dart';
import 'language_card.dart';
import 'members_card.dart';
import 'photos_card.dart';
import 'recovery_card.dart';
import 'removed_card.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final farm = ref.watch(farmProvider).value;
    final isRemoved = ref.watch(isRemovedProvider);
    // The server refuses everything from someone who is not in the farm.
    final account = isRemoved ? null : ref.watch(accountProvider).value;
    final failed = ref.watch(failedProvider).value ?? const [];
    final takesPhotos = ref.watch(takesPhotosProvider).value ?? false;
    return AppPage(
      title: l10n.settingsTitle,
      backLabel: l10n.back,
      slivers: [
        if (farm != null)
          // Not a lazy list: it would forget a typed name or a new recovery key
          // as soon as the card is scrolled away.
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                if (isRemoved)
                  const RemovedCard()
                else if (failed.isNotEmpty)
                  FailedCard(failed),
                FarmCard(farm),
                if (account != null) MembersCard(me: account),
                // A new key when another phone changes them, to show its values.
                GroupsCard(farm.settings, key: ValueKey(farm.settings)),
                const LanguageCard(),
                if (takesPhotos) const PhotosCard(),
                if (account != null) const RecoveryCard(),
                const BackupCard(),
                const HerdTableCard(),
                if (account != null)
                  OutlinedButton(
                    onPressed: ref.read(syncServiceProvider).syncNow,
                    child: Text(
                      l10n.settingsSyncNow,
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
