import 'package:material_ui/material_ui.dart';

import 'theme.dart';

enum TaskTone {
  normal(AppColors.accent, AppColors.accentSoft, AppColors.accent),
  warning(AppColors.warnLine, AppColors.warnSoft, AppColors.warn),

  /// Can wait.
  quiet(AppColors.lineStrong, AppColors.quiet, AppColors.text);

  const TaskTone(this.stripe, this.soft, this.strong);

  final Color stripe;
  final Color soft;
  final Color strong;
}

/// Something to do on the farm: what, why, and the way to do it.
class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.title,
    required this.hint,
    this.action,
    this.tone = TaskTone.normal,
    this.onTap,
  }) : assert((action == null) == (onTap == null));

  final String title;
  final String hint;

  /// Null when there is nothing to press.
  final String? action;
  final TaskTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: text.titleMedium),
          const SizedBox(height: 4),
          Text(hint, style: text.bodySmall),
          if (action case final action?) ...[
            const SizedBox(height: 10),
            DecoratedBox(
              decoration: ShapeDecoration(
                color: tone.soft,
                shape: const StadiumBorder(),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                child: Text(
                  action,
                  style: text.labelLarge!.copyWith(color: tone.strong),
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return Material(
      color: AppColors.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
      child: Stack(
        children: [
          SizedBox(
            width: double.infinity,
            child: onTap == null
                ? content
                : Semantics(
                    button: true,
                    child: InkWell(onTap: onTap, child: content),
                  ),
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 5,
            child: ColoredBox(color: tone.stripe),
          ),
        ],
      ),
    );
  }
}
