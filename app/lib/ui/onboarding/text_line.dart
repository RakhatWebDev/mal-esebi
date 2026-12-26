import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../common/labeled_field.dart';

/// A field for one line of text: a name, or a code when [isCode].
class TextLine extends StatelessWidget {
  const TextLine({
    super.key,
    required this.label,
    required this.controller,
    this.isCode = false,
    this.error,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final bool isCode;
  final String? error;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => LabeledField(
    label: label,
    child: TextField(
      controller: controller,
      autocorrect: !isCode,
      enableSuggestions: !isCode,
      textCapitalization: isCode
          ? TextCapitalization.characters
          : TextCapitalization.sentences,
      textInputAction: onSubmitted == null
          ? TextInputAction.next
          : TextInputAction.done,
      inputFormatters: [LengthLimitingTextInputFormatter(60)],
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      // A long explanation takes many lines when the text is large.
      decoration: InputDecoration(errorText: error, errorMaxLines: 12),
      onChanged: onChanged,
      onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
    ),
  );
}

/// Null for an empty field.
String? textOrNull(TextEditingController controller) {
  final text = controller.text.trim();
  return text.isEmpty ? null : text;
}

/// How many letters and digits were typed. The server ignores the rest, so
/// spaces and dashes in a code are fine.
int codeLength(String typed) =>
    RegExp(r'[\p{L}\p{N}]', unicode: true).allMatches(typed).length;
