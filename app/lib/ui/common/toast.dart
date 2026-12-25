import 'dart:math';

import 'package:material_ui/material_ui.dart';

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
