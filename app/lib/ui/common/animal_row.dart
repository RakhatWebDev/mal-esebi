import 'package:material_ui/material_ui.dart';

import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import 'animal_avatar.dart';
import 'theme.dart';

/// One animal in a list.
class AnimalRow extends StatelessWidget {
  const AnimalRow({
    super.key,
    required this.id,
    required this.species,
    required this.tag,
    required this.group,
    required this.details,
    this.isExample = false,
    required this.onTap,
  });

  final String id;
  final Species species;
  final String tag;

  /// Name of the group for one animal, e.g. «Корова».
  final String group;

  /// The second line: age and weight.
  final String details;
  final bool isExample;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Material(
      color: AppColors.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            spacing: 12,
            children: [
              AnimalAvatar(id: id, species: species),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${l10n.animalTitle(tag)} · $group',
                          style: text.labelLarge,
                        ),
                        if (isExample) const _ExampleMark(),
                      ],
                    ),
                    Text(details, style: text.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExampleMark extends StatelessWidget {
  const _ExampleMark();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const ShapeDecoration(
      color: AppColors.quiet,
      shape: StadiumBorder(),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Text(
        AppLocalizations.of(context).herdExample,
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ),
  );
}
