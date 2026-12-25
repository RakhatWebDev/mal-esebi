import 'package:material_ui/material_ui.dart';

import '../common/theme.dart';

/// Two or more buttons in a row, one of them chosen.
class Choice<T> extends StatelessWidget {
  const Choice({
    super.key,
    required this.options,
    required this.chosen,
    required this.onChosen,
  });

  /// Every value with its name.
  final Map<T, String> options;
  final T chosen;
  final ValueChanged<T> onChosen;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        for (final MapEntry(key: value, value: name) in options.entries)
          Expanded(child: _button(context, value, name)),
      ],
    ),
  );

  Widget _button(BuildContext context, T value, String name) {
    final isChosen = value == chosen;
    return Semantics(
      checked: isChosen,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: isChosen ? AppColors.accent : AppColors.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: isChosen ? AppColors.accent : AppColors.lineStrong,
            width: 1.5,
          ),
        ),
        child: InkWell(
          onTap: () => onChosen(value),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            alignment: Alignment.center,
            child: Text(
              name,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge!
                  .copyWith(color: isChosen ? Colors.white : AppColors.text),
            ),
          ),
        ),
      ),
    );
  }
}
