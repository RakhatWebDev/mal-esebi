import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/examples.dart';
import '../../l10n/app_localizations.dart';
import '../import/herd_list_screen.dart';
import '../shell/router.dart';
import 'app_card.dart';
import 'clock.dart';

/// Shown instead of the lists until the first animal is added.
class EmptyHerd extends ConsumerStatefulWidget {
  const EmptyHerd({super.key});

  @override
  ConsumerState<EmptyHerd> createState() => _EmptyHerdState();
}

class _EmptyHerdState extends ConsumerState<EmptyHerd> {
  var _adding = false;

  Future<void> _addExamples() async {
    if (_adding) return;
    setState(() => _adding = true);
    // This card is gone after the first animal, and [ref] with it.
    final animals = ref.read(animalRepositoryProvider);
    final weighings = ref.read(weighingRepositoryProvider);
    final herd = exampleHerd(ref.read(todayProvider));
    try {
      for (final (:animal, weighings: history) in herd) {
        final id = await animals.add(
          animal,
          firstWeighing: history.firstOrNull,
        );
        for (final weighing in history.skip(1)) {
          await weighings.add(id, weighing);
        }
      }
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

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
          OutlinedButton(
            onPressed: () => openHerdList(context),
            child: Text(l10n.importTitle, textAlign: TextAlign.center),
          ),
          TextButton(
            onPressed: _addExamples,
            child: Text(l10n.emptyAddExamples, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}
