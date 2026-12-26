import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../common/labeled_field.dart';

/// Opens the scanner. Stands after a field for the number of an animal, see
/// [LabeledField.trailing].
class ScanButton extends StatelessWidget {
  const ScanButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton.outlined(
      tooltip: AppLocalizations.of(context).scanTitle,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        foregroundColor: colors.primary,
        backgroundColor: colors.surface,
        side: BorderSide(color: colors.primary, width: 1.5),
      ).merge(LabeledField.buttonStyle),
      icon: const Icon(Icons.qr_code_scanner),
    );
  }
}
