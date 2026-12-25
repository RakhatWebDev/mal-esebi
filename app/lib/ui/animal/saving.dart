import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../common/toast.dart';

/// For a form with a button that saves it.
mixin Saving<T extends StatefulWidget> on State<T> {
  bool _isSaving = false;

  /// Does nothing while the previous [action] is not finished, so pressing the
  /// button twice saves once. The person learns when the phone could not save.
  Future<void> save(Future<void> Function() action) async {
    if (_isSaving) return;
    _isSaving = true;
    try {
      await action();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (mounted) {
        showToast(context, AppLocalizations.of(context).errorUnknown);
      }
    } finally {
      _isSaving = false;
    }
  }
}
