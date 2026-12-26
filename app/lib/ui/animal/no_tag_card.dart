import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/models.dart';
import '../../domain/tagging.dart';
import '../../l10n/app_localizations.dart';
import '../common/app_card.dart';
import '../common/clock.dart';
import '../common/theme.dart';
import 'dates.dart';
import 'tag_screen.dart';

/// Says that the number of the animal is temporary and when it needs a tag.
class NoTagCard extends ConsumerWidget {
  const NoTagCard(this.animal, {super.key});

  final Animal animal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final deadline = switch (animal.birthDate) {
      final birth? => tagDeadline(birth),
      null => null,
    };
    final isLate = deadline != null && deadline < ref.watch(todayProvider);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.animalNoTag, style: text.titleMedium),
                if (deadline != null)
                  Text(
                    l10n.animalTagDue(formatDate(deadline)),
                    style: isLate
                        ? text.labelLarge!.copyWith(color: AppColors.danger)
                        : text.bodySmall,
                  ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: () => openTagScreen(context, animal),
            child: Text(l10n.tagPlaced, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}

void openTagScreen(BuildContext context, Animal animal) => Navigator.push(
  context,
  MaterialPageRoute<void>(builder: (_) => TagScreen(animal)),
);
