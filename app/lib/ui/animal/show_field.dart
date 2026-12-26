import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Whether the keyboard opens when the app itself puts the cursor into a field.
///
/// Safari opens it only when a person touches the field. A cursor without a
/// keyboard would look as if the field were broken.
final appOpensKeyboard = !kIsWeb || defaultTargetPlatform != TargetPlatform.iOS;

/// Scrolls to the field with a mistake and puts the cursor into it.
void showField(FocusNode field) {
  if (appOpensKeyboard) field.requestFocus();
  // After the error text has taken its place.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final context = field.context;
    if (context != null && context.mounted) {
      Scrollable.ensureVisible(context, alignment: 0.3);
    }
  });
}
