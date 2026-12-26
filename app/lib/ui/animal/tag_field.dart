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
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String? hint;
  final String? error;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) => LabeledField(
    label: label,
    child: TextField(
      controller: controller,
      focusNode: focusNode,
      // Tags are numbers; letters can still be pasted.
      keyboardType: TextInputType.number,
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      decoration: InputDecoration(hintText: hint, errorText: error),
      onChanged: (_) => onChanged?.call(),
    ),
  );
}
