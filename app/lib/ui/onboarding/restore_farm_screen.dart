import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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
  bool _wrong = false;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    if (codeLength(_key.text) != _keyLength) {
      setState(() => _wrong = true);
      return;
    }
    await ask(
      (farm) => farm.restore(_key.text),
      (farm) => farm == null
          ? setState(() => _wrong = true)
          : openJoinedFarm(context, ref, farm),
    );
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
          error: _wrong ? l10n.errorRecoveryKey : null,
          onChanged: (_) => setState(() => _wrong = false),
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
