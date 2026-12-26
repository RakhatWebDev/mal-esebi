import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../common/task_card.dart';
import '../shell/router.dart';

/// Sends a person from the browser of an iPhone to the Home Screen, see
/// `inIphoneBrowserProvider`.
class HomeScreenHint extends StatelessWidget {
  const HomeScreenHint({super.key, required this.hasRecords});

  /// Records do not go to the Home Screen by themselves, a copy takes them.
  final bool hasRecords;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return hasRecords
        ? TaskCard(
            title: l10n.homeScreenMoveTitle,
            hint: l10n.homeScreenMoveHint,
            action: l10n.settingsBackup,
            tone: TaskTone.warning,
            onTap: () => context.go(Routes.settings),
          )
        : TaskCard(
            title: l10n.homeScreenTitle,
            hint: l10n.homeScreenHint,
            tone: TaskTone.warning,
          );
  }
}
