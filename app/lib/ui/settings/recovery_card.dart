import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../common/theme.dart';
import '../onboarding/server_request.dart';
import 'section_card.dart';

/// A key that opens the farm on another phone if this one is lost.
class RecoveryCard extends ConsumerStatefulWidget {
  const RecoveryCard({super.key});

  @override
  ConsumerState<RecoveryCard> createState() => _RecoveryCardState();
}

class _RecoveryCardState extends ConsumerState<RecoveryCard>
    with ServerRequest {
  String? _key;

  Future<void> _create() => ask(
    (farm) => farm.createRecoveryKey(),
    (key) => setState(() => _key = _inGroups(key)),
  );

  /// «ABCD EFGH …» is easier to write down. The server ignores the spaces.
  static String _inGroups(String key) => key
      .replaceAllMapped(RegExp('.{4}'), (group) => '${group[0]} ')
      .trimRight();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return SectionCard(
      title: l10n.settingsRecoveryKey,
      children: [
        Text(l10n.settingsRecoveryKeyHint, style: text.bodySmall),
        if (_key case final key?) ...[
          Text(key, style: text.titleLarge!.copyWith(color: AppColors.accent)),
          Text(l10n.settingsRecoveryKeyOnce),
          OutlinedButton(
            onPressed: () => Clipboard.setData(ClipboardData(text: key)),
            child: Text(MaterialLocalizations.of(context).copyButtonLabel),
          ),
        ] else ...[
          Text(l10n.settingsRecoveryKeyReplaces, style: text.bodySmall),
          OutlinedButton(
            onPressed: busy ? null : _create,
            child: Text(
              l10n.settingsRecoveryKeyCreate,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ],
    );
  }
}
