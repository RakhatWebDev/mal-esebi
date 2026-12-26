import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/farm_data.dart';
import 'section_card.dart';

final failedProvider = StreamProvider<List<Op>>(
  (ref) => ref.watch(syncServiceProvider).watchFailed(),
);

/// Changes that the server refused, and why.
class FailedCard extends ConsumerWidget {
  const FailedCard(this.failed, {super.key});

  final List<Op> failed;

  /// A phone that lost access can have hundreds, all for one reason.
  static const _shown = 20;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final tags = {
      for (final entry in ref.watch(herdProvider).value ?? const [])
        entry.id: entry.tag,
    };
    final lines = {
      for (final op in failed)
        [
          if (op.patch['tag'] ??
                  tags[op.entityId] ??
                  tags[op.patch['animal_id']]
              case final String tag)
            '${l10n.animalTitle(tag)}.',
          l10n.failedReason(op.error ?? ''),
        ].join(' '),
    };
    return SectionCard(
      title: l10n.failedTitle,
      children: [
        for (final line in lines.take(_shown)) Text(line),
        OutlinedButton(
          onPressed: ref.read(syncServiceProvider).retryFailed,
          child: Text(l10n.failedRetry, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
