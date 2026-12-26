import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../data/services/farm_membership.dart';
import '../../domain/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../common/confirm_dialog.dart';
import '../common/toast.dart';
import '../shell/router.dart';
import 'first_start.dart';
import 'server_request.dart';
import 'start_page.dart';
import 'text_line.dart';

class JoinFarmScreen extends ConsumerStatefulWidget {
  const JoinFarmScreen({super.key});

  @override
  ConsumerState<JoinFarmScreen> createState() => _JoinFarmScreenState();
}

class _JoinFarmScreenState extends ConsumerState<JoinFarmScreen>
    with ServerRequest {
  static const _codeLength = 6;

  final _code = TextEditingController();
  final _person = TextEditingController();
  LocalizedText? _error;

  @override
  void dispose() {
    _code.dispose();
    _person.dispose();
    super.dispose();
  }

  Future<void> _join({bool forgetRefused = false}) async {
    // The server counts wrong codes and stops listening after ten.
    if (codeLength(_code.text) != _codeLength) {
      setState(() => _error = (l10n) => l10n.errorJoinCode);
      return;
    }
    try {
      await ask(
        (farm) => farm.join(
          _code.text,
          displayName: textOrNull(_person),
          forgetRefused: forgetRefused,
        ),
        (farm) => farm == null
            ? setState(() => _error = (l10n) => l10n.errorJoinCode)
            : openJoinedFarm(context, ref, farm),
      );
    } on HerdTakenException {
      if (mounted) setState(() => _error = (l10n) => l10n.errorJoinOther);
    } on RefusedChangesException catch (refused) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      final sure = await confirm(
        context,
        question: l10n.joinOtherConfirm(refused.count),
        action: l10n.joinSubmit,
      );
      if (sure && mounted) await _join(forgetRefused: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return StartPage(
      title: l10n.startJoin,
      backLabel: l10n.back,
      children: [
        TextLine(
          label: l10n.fieldJoinCode,
          controller: _code,
          isCode: true,
          error: _error?.call(l10n),
          onChanged: (_) => setState(() => _error = null),
        ),
        TextLine(
          label: l10n.fieldMemberName,
          controller: _person,
          onSubmitted: _join,
        ),
        FilledButton(
          onPressed: busy ? null : _join,
          child: Text(l10n.joinSubmit, textAlign: TextAlign.center),
        ),
      ],
    );
  }
}

void openJoinedFarm(BuildContext context, WidgetRef ref, Farm farm) {
  ref.read(firstStartOpenProvider.notifier).done();
  // The exchange gives up on a farm that has removed the person.
  unawaited(ref.read(syncServiceProvider).syncNow());
  showToast(context, AppLocalizations.of(context).doneJoined(farm.name));
  leaveStart(context, Routes.today);
}
