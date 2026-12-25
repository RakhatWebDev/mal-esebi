import 'package:material_ui/material_ui.dart';

/// An input with its name above it. A screen reader reads them together.
class LabeledField extends StatelessWidget {
  const LabeledField({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        child,
      ],
    ),
  );
}
