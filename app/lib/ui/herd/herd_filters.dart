import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/herd.dart';
import '../../l10n/app_localizations.dart';
import '../common/numbers.dart';
import '../common/theme.dart';
import 'herd_view.dart';

/// Filters in one line that scrolls sideways, each with its number of animals.
class HerdFilters extends ConsumerWidget {
  const HerdFilters({super.key, required this.counts});

  final HerdCounts counts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen = ref.watch(herdViewProvider).filter;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 8,
        children: [
          for (final filter in HerdFilter.values)
            if (filter.group == null ||
                counts.of(filter) > 0 ||
                filter == chosen)
              _FilterButton(
                key: ValueKey(filter),
                label: _name(AppLocalizations.of(context), filter),
                count: counts.of(filter),
                chosen: filter == chosen,
                onTap: () => ref.read(herdViewProvider.notifier).choose(filter),
              ),
        ],
      ),
    );
  }

  static String _name(AppLocalizations l10n, HerdFilter filter) =>
      switch (filter) {
        HerdFilter.all => l10n.filterAll,
        HerdFilter.needsWeighing => l10n.filterWeigh,
        HerdFilter.approxAge => l10n.filterApprox,
        HerdFilter.noTag => l10n.filterNoTag,
        HerdFilter.due => l10n.filterDue,
        HerdFilter.left => l10n.filterLeft,
        _ => l10n.groupPlural(filter.group!.code),
      };
}

class _FilterButton extends StatefulWidget {
  const _FilterButton({
    super.key,
    required this.label,
    required this.count,
    required this.chosen,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool chosen;
  final VoidCallback onTap;

  @override
  State<_FilterButton> createState() => _FilterButtonState();
}

class _FilterButtonState extends State<_FilterButton> {
  @override
  void initState() {
    super.initState();
    if (widget.chosen) _show();
  }

  @override
  void didUpdateWidget(_FilterButton old) {
    super.didUpdateWidget(old);
    if (widget.chosen && !old.chosen) _show();
  }

  /// Scrolls to this button: it may be chosen on another screen while the page
  /// here is in the middle of the list.
  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    // No size yet means that the list is behind the page of an animal that was
    // opened from another section.
    if (!(context.findRenderObject()! as RenderBox).hasSize) return;
    Scrollable.ensureVisible(context, alignment: 0.5);
  });

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge!;
    return Semantics(
      button: true,
      selected: widget.chosen,
      child: Material(
        color: widget.chosen ? AppColors.accent : AppColors.card,
        clipBehavior: Clip.antiAlias,
        shape: StadiumBorder(
          side: BorderSide(
            color: widget.chosen ? AppColors.accent : AppColors.lineStrong,
            width: 1.5,
          ),
        ),
        child: InkWell(
          onTap: widget.onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  '${widget.label} ${formatNumber(widget.count)}',
                  style: widget.chosen
                      ? style.copyWith(color: Colors.white)
                      : style,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
