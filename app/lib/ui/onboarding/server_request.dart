import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/remote/auth_client.dart';
import '../../data/services/farm_membership.dart';
import '../../l10n/app_localizations.dart';
import '../common/toast.dart';

/// A text that follows the language when it is changed on the screen.
typedef LocalizedText = String Function(AppLocalizations l10n);

/// For a widget with a button that needs the server.
mixin ServerRequest<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  /// True while the server has not answered: buttons are off.
  bool busy = false;

  /// Runs [request] and then [onDone] with its answer, if the widget is still
  /// on the screen. A failure is explained in a message.
  Future<void> ask<R>(
    Future<R> Function(FarmMembership farm) request,
    void Function(R answer) onDone,
  ) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final answer = await request(ref.read(farmMembershipProvider)!);
      if (mounted) onDone(answer);
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      showToast(context, _explain(AppLocalizations.of(context), failure.kind));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _explain(AppLocalizations l10n, AuthFailureKind kind) =>
      switch (kind) {
        AuthFailureKind.network => l10n.errorNetwork,
        AuthFailureKind.tooManyAttempts => l10n.errorTooManyAttempts,
        AuthFailureKind.forbidden => l10n.failedReason('forbidden'),
        AuthFailureKind.unknown => l10n.errorUnknown,
      };
}
