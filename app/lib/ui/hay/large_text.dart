import 'package:material_ui/material_ui.dart';

/// Whether the text is enlarged in the phone settings so much that things side
/// by side no longer fit on a narrow phone.
bool hasLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 18;
