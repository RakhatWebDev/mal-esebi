import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repositories/animal_repository.dart';
import '../../domain/groups.dart';
import '../../l10n/app_localizations.dart';
import '../common/animal_row.dart';
import '../common/clock.dart';
import '../common/farm_data.dart';
import 'leave_texts.dart';

/// An animal that left the herd, in a list. Its group and its age are those of
/// the day on which it left.
class LeftRow extends ConsumerWidget {
  const LeftRow(this.animal, {super.key, required this.onTap});

  final HerdEntry animal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final today = ref.watch(todayProvider);
    final settings = ref.watch(farmProvider).requireValue.settings;
    return AnimalRow(
      id: animal.id,
      species: animal.species,
      tag: animal.tag,
      group: l10n.groupSingle(
        groupOf(animal, animal.leftDate ?? today, settings).code,
      ),
      details: leftDetails(l10n, animal, today: today),
      isExample: animal.isExample,
      onTap: onTap,
    );
  }
}
