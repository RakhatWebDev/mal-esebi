import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'labeled_field.dart';
import 'numbers.dart';

/// A field for kilograms, tonnes and counts.
///
/// Lets in only digits and one comma; a typed dot becomes a comma. Read the
/// value with [parseNumber] or [onChanged].
class NumberField extends StatelessWidget {
  const NumberField({
    super.key,
    required this.label,
    required this.controller,
    this.decimals = 1,
    this.hint,
    this.error,
    this.focusNode,
    this.textInputAction,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;

  /// Digits after the comma; 0 for whole numbers.
  final int decimals;
  final String? hint;
  final String? error;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;

  /// Gets null when the field is empty.
  final ValueChanged<double?>? onChanged;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => LabeledField(
    label: label,
    child: TextField(
      controller: controller,
      focusNode: focusNode,
      cursorOpacityAnimates: false,
      textInputAction: textInputAction,
      keyboardType: decimals == 0
          ? TextInputType.number
          : const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [_NumberFormatter(decimals)],
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      decoration: InputDecoration(hintText: hint, errorText: error),
      onChanged: (text) => onChanged?.call(parseNumber(text)),
      onSubmitted: (_) => onSubmitted?.call(),
    ),
  );
}

class _NumberFormatter extends TextInputFormatter {
  _NumberFormatter(this.decimals);

  final int decimals;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final cursor = newValue.selection.extentOffset;
    return TextEditingValue(
      text: _clean(newValue.text),
      selection: TextSelection.collapsed(
        offset: cursor < 0
            ? cursor
            : _clean(newValue.text.substring(0, cursor)).length,
      ),
    );
  }

  String _clean(String raw) {
    final clean = StringBuffer();
    int? decimalsLeft;
    for (final char in raw.split('')) {
      if (char == ',' || char == '.') {
        if (decimals == 0 || decimalsLeft != null) break;
        decimalsLeft = decimals;
        clean.write(',');
      } else if (_digit.hasMatch(char)) {
        if (decimalsLeft == 0) break;
        if (decimalsLeft != null) decimalsLeft--;
        clean.write(char);
      }
    }
    return '$clean';
  }

  static final _digit = RegExp(r'\d');
}
