import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Takes the message away at once, when it would cover what is pressed next.
void hideToast(BuildContext context) =>
    ScaffoldMessenger.of(context).removeCurrentSnackBar();

/// A short message over the bottom bar, e.g. «№ 0412 добавлено».
void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        width: min(MediaQuery.sizeOf(context).width - 32, 448),
        duration: const Duration(milliseconds: 2600),
        content: Text(message, textAlign: TextAlign.center),
      ),
    );
}
