import 'package:material_ui/material_ui.dart';

import '../common/labeled_field.dart';

/// A field for the number of an ear tag.
class TagField extends StatelessWidget {
  const TagField({
    super.key,
    required this.label,
    required this.controller,
    this.focusNode,
    this.hint,
    this.error,
    this.helper,
    this.keyboardType = TextInputType.number,
    this.onChanged,
    this.onSubmitted,
    this.trailing,
  });

  final String label;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? hint;
  final String? error;

  /// Stands under the field while there is no [error].
  final String? helper;
  final TextInputType keyboardType;
  final VoidCallback? onChanged;

  /// With it, the key of the keyboard does not close it.
  final VoidCallback? onSubmitted;

  /// See [LabeledField.trailing].
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => LabeledField(
    label: label,
    trailing: trailing,
    child: TextField(
      controller: controller,
      focusNode: focusNode,
      cursorOpacityAnimates: false,
      // Tags are numbers; letters can still be pasted.
      keyboardType: keyboardType,
      textInputAction: onSubmitted == null ? null : TextInputAction.next,
      autocorrect: false,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        hintText: hint,
        errorText: error,
        helperText: helper,
      ),
      onChanged: (_) => onChanged?.call(),
      onSubmitted: (_) => onSubmitted?.call(),
    ),
  );
}
