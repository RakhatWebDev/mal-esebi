import 'package:material_ui/material_ui.dart';

/// An input with its name above it. A screen reader reads them together.
class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.child,
    this.trailing,
  });

  final String label;
  final Widget child;

  /// A button after the input, with [buttonStyle].
  final Widget? trailing;

  /// How much of the width [trailing] takes from the input.
  static const trailingWidth = _buttonSize + _gap;

  /// As high as the input.
  static final buttonStyle = IconButton.styleFrom(
    fixedSize: const Size.square(_buttonSize),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  );

  static const _buttonSize = 50.0;
  static const _gap = 8.0;

  @override
  Widget build(BuildContext context) {
    final name = Text(label, style: Theme.of(context).textTheme.bodySmall);
    final trailing = this.trailing;
    if (trailing == null) return MergeSemantics(child: _column(name, child));
    // The name goes only to the input, otherwise it would be read together with
    // the button.
    return _column(
      ExcludeSemantics(child: name),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: _gap,
        children: [
          Expanded(
            child: MergeSemantics(
              child: Semantics(label: label, child: child),
            ),
          ),
          trailing,
        ],
      ),
    );
  }

  static Widget _column(Widget name, Widget input) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [name, input],
  );
}
