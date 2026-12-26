import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../shell/router.dart';
import 'first_start.dart';
import 'start_page.dart';

/// The first screen of the app.
class StartScreen extends ConsumerWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return StartPage(
      title: l10n.startTitle,
      children: [
        const StartChoices(),
        Text(l10n.startBackupHint),
        TextButton(
          onPressed: () {
            ref.read(firstStartOpenProvider.notifier).postpone();
            leaveStart(context, Routes.today);
          },
          child: Text(l10n.startLater),
        ),
      ],
    );
  }
}

/// The ways to put the farm on the server. Also in the settings, for those who
/// pressed «Позже».
class StartChoices extends StatelessWidget {
  const StartChoices({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(l10n.startHint),
        FilledButton(
          onPressed: () => context.push(Routes.createFarm),
          child: Text(l10n.startCreate, textAlign: TextAlign.center),
        ),
        OutlinedButton(
          onPressed: () => context.push(Routes.joinFarm),
          child: Text(l10n.startJoin, textAlign: TextAlign.center),
        ),
        TextButton(
          onPressed: () => context.push(Routes.restoreFarm),
          child: Text(l10n.startRestore, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
