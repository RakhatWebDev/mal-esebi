import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/services/farm_membership.dart';
import '../../l10n/app_localizations.dart';
import 'join_farm_screen.dart';
import 'server_request.dart';
import 'start_page.dart';
import 'text_line.dart';

/// Opens the farm of a lost phone.
class RestoreFarmScreen extends ConsumerStatefulWidget {
  const RestoreFarmScreen({super.key});

  @override
  ConsumerState<RestoreFarmScreen> createState() => _RestoreFarmScreenState();
}

class _RestoreFarmScreenState extends ConsumerState<RestoreFarmScreen>
    with ServerRequest {
  static const _keyLength = 26;

  final _key = TextEditingController();
  LocalizedText? _error;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    if (codeLength(_key.text) != _keyLength) {
      setState(() => _error = (l10n) => l10n.errorRecoveryKey);
      return;
    }
    try {
      await ask(
        (farm) => farm.restore(_key.text),
        (farm) => farm == null
            ? setState(() => _error = (l10n) => l10n.errorRecoveryKey)
            : openJoinedFarm(context, ref, farm),
      );
    } on HerdTakenException {
      if (mounted) setState(() => _error = (l10n) => l10n.errorJoinOther);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return StartPage(
      title: l10n.startRestore,
      backLabel: l10n.back,
      children: [
        TextLine(
          label: l10n.settingsRecoveryKey,
          controller: _key,
          isCode: true,
          error: _error?.call(l10n),
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: _restore,
        ),
        FilledButton(
          onPressed: busy ? null : _restore,
          child: Text(l10n.startRestore, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}
