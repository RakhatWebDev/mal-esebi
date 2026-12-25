import 'package:material_ui/material_ui.dart';

import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import 'choice.dart';

class SpeciesSexFields extends StatelessWidget {
  const SpeciesSexFields({
    super.key,
    required this.species,
    required this.sex,
    required this.onSpecies,
    required this.onSex,
  });

  final Species species;
  final Sex sex;
  final ValueChanged<Species> onSpecies;
  final ValueChanged<Sex> onSex;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.fieldSpeciesSex,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 6),
        Choice(
          options: {for (final s in Species.values) s: l10n.species(s.code)},
          chosen: species,
          onChosen: onSpecies,
        ),
        const SizedBox(height: 8),
        Choice(
          options: {for (final s in Sex.values) s: l10n.sex(s.code)},
          chosen: sex,
          onChosen: onSex,
        ),
      ],
    );
  }
}
