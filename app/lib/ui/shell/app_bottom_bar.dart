import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../common/app_icon.dart';
import '../common/theme.dart';
import 'app_page.dart';

/// The five sections, with a raised button for the most frequent work.
class AppBottomBar extends StatelessWidget {
  const AppBottomBar({super.key, required this.current, required this.onOpen});

  /// Index of the open section.
  final int current;
  final ValueChanged<int> onOpen;

  /// How far the round button stands above the bar.
  static const _raise = 26.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget section(int index, AppIcons icon, String label) => Expanded(
      // A longer name gets more room, so that no name has to shrink.
      flex: label.length + 3,
      child: _Section(
        icon: icon,
        label: label,
        isOpen: index == current,
        onTap: () => onOpen(index),
      ),
    );

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: l10n.navLabel,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Stack(
          children: [
            const Positioned.fill(
              top: _raise,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.card,
                  border: Border(top: BorderSide(color: AppColors.line)),
                ),
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: SafeArea(
                top: false,
                child: Align(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppPage.maxWidth,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                section(0, AppIcons.today, l10n.tabToday),
                                section(1, AppIcons.herd, l10n.tabHerd),
                              ],
                            ),
                          ),
                          _WeighButton(
                            label: l10n.tabWeigh,
                            isOpen: current == 2,
                            onTap: () => onOpen(2),
                          ),
                          Expanded(
                            child: Row(
                              children: [
                                section(3, AppIcons.add, l10n.tabAdd),
                                section(4, AppIcons.hay, l10n.tabHay),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.label,
    required this.isOpen,
    required this.onTap,
  });

  final AppIcons icon;
  final String label;
  final bool isOpen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isOpen ? AppColors.accent : AppColors.muted;
    return Semantics(
      container: true,
      button: true,
      selected: isOpen,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, color: color, stroke: isOpen ? 2.2 : 1.8),
              _Label(label, color: color, isBold: isOpen),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeighButton extends StatelessWidget {
  const _WeighButton({
    required this.label,
    required this.isOpen,
    required this.onTap,
  });

  final String label;
  final bool isOpen;
  final VoidCallback onTap;

  static const _size = 66.0;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    selected: isOpen,
    child: InkResponse(
      onTap: onTap,
      radius: _size * 0.7,
      child: SizedBox(
        width: _size,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.accent,
                border: Border.all(color: AppColors.background, width: 4),
              ),
              child: const SizedBox.square(
                dimension: _size,
                child: Center(
                  child: AppIcon(
                    AppIcons.weigh,
                    size: 30,
                    stroke: 2,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            _Label(label, color: AppColors.accent, isBold: true),
          ],
        ),
      ),
    ),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text, {required this.color, required this.isBold});

  final String text;
  final Color color;
  final bool isBold;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      maxLines: 1,
      style: TextStyle(
        fontSize: 16,
        height: 1.35,
        fontWeight: isBold ? FontWeight.w600 : FontWeight.w400,
        color: color,
      ),
    ),
  );
}
