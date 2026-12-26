import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../common/number_field.dart';
import '../common/numbers.dart';
import '../common/toast.dart';

/// A number that is saved while it is typed. An emptied field gets back the
/// number from before.
class SavedNumberField extends StatefulWidget {
  const SavedNumberField({
    super.key,
    required this.label,
    required this.value,
    required this.max,
    this.decimals = 1,
    this.hint,
    required this.onSave,
  });

  final String label;

  /// The saved number. Null shows an empty field with [hint].
  final double? value;

  /// A larger number is saved as this one.
  final double max;
  final int decimals;
  final String? hint;
  final Future<void> Function(double number) onSave;

  @override
  State<SavedNumberField> createState() => _SavedNumberFieldState();
}

class _SavedNumberFieldState extends State<SavedNumberField> {
  late final _text = TextEditingController(text: _savedText);
  late final _focus = FocusNode()..addListener(_onFocus);

  /// The saved number when the typing began.
  double? _before;

  String get _savedText => switch (widget.value) {
    final value? => formatNumber(value, decimals: widget.decimals),
    null => '',
  };

  // While a person types, the text is theirs: `40,` must not become `40`, and
  // a change from another phone must not replace it.
  void _onFocus() {
    if (_focus.hasFocus) {
      _before = widget.value;
    } else {
      _text.text = _savedText;
    }
  }

  /// Saves every number, not only when the one before is saved: they are typed
  /// faster.
  Future<void> _save(double number) async {
    try {
      await widget.onSave(number.clamp(0, widget.max).toDouble());
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (mounted) {
        showToast(context, AppLocalizations.of(context).errorUnknown);
      }
    }
  }

  @override
  void didUpdateWidget(SavedNumberField old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && !_focus.hasFocus) _text.text = _savedText;
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NumberField(
    label: widget.label,
    controller: _text,
    focusNode: _focus,
    decimals: widget.decimals,
    hint: widget.hint,
    textInputAction: TextInputAction.done,
    // Deleting «180» digit by digit saves «18» and «1» on the way.
    onChanged: (number) => _save(number ?? _before ?? 0),
  );
}
