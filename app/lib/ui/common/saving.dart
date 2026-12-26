import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import 'toast.dart';

/// Does [action], which saves something, and tells the person when the phone
/// could not.
Future<void> saveOrTell(
  BuildContext context,
  Future<void> Function() action,
) async {
  // Whoever has [context] may be gone after the first of several changes.
  final page = Navigator.of(context).context;
  try {
    await action();
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    if (page.mounted) {
      showToast(page, AppLocalizations.of(page).errorUnknown);
    }
  }
}

/// For a form with a button that saves it.
mixin Saving<T extends StatefulWidget> on State<T> {
  bool _isSaving = false;

  /// Like [saveOrTell], but does nothing while the previous [action] is not
  /// finished, so pressing the button twice saves once.
  Future<void> save(Future<void> Function() action) async {
    if (_isSaving) return;
    _isSaving = true;
    await saveOrTell(context, action);
    _isSaving = false;
  }
}
