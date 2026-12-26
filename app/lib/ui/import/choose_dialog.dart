import 'package:material_ui/material_ui.dart';

import '../common/theme.dart';

/// Lets the person choose one of the [options], which have their names. Null
/// when the dialog was closed without a choice.
Future<({T value})?> chooseFrom<T>(
  BuildContext context, {
  required String title,
  required Map<T, String> options,
  required T chosen,
}) => showDialog(
  context: context,
  builder: (context) => Dialog(
    clipBehavior: Clip.antiAlias,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            for (final MapEntry(key: value, value: name) in options.entries)
              _Option(
                name: name,
                isChosen: value == chosen,
                onTap: () => Navigator.pop(context, (value: value)),
              ),
          ],
        ),
      ),
    ),
  ),
);

class _Option extends StatelessWidget {
  const _Option({
    required this.name,
    required this.isChosen,
    required this.onTap,
  });

  final String name;
  final bool isChosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: isChosen,
    inMutuallyExclusiveGroup: true,
    child: InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(name, style: Theme.of(context).textTheme.labelLarge),
            ),
            if (isChosen) const Icon(Icons.check, color: AppColors.accent),
          ],
        ),
      ),
    ),
  );
}
