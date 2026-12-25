import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../shell/router.dart';
import 'app_card.dart';

/// Shown instead of the lists until the first animal is added.
class EmptyHerd extends StatelessWidget {
  const EmptyHerd({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(
            l10n.emptyTitle,
            style: text.titleLarge,
            textAlign: TextAlign.center,
          ),
          Text(
            l10n.emptyHint,
            style: text.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          FilledButton(
            onPressed: () => context.go(Routes.add),
            child: Text(l10n.emptyAddOne, textAlign: TextAlign.center),
          ),
          OutlinedButton(
            onPressed: () => context.go(Routes.addMany),
            child: Text(l10n.emptyAddMany, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}
