import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'language_button.dart';
import 'sync_badge.dart';

/// A screen: the header and the content under it, scrolled together.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    this.overline,
    this.backLabel,
    this.actions = const [],
    this.slivers = const [],
  });

  final String title;

  /// A small line above [title], e.g. today's date.
  final String? overline;

  /// Set on a screen that was opened from another one: shows a link back.
  final String? backLabel;

  /// Buttons to the left of the language button.
  final List<Widget> actions;

  /// Wrap several cards in [CardList].
  final List<Widget> slivers;

  /// Wider screens keep the width of a large phone.
  static const maxWidth = 480.0;
  static const margin = 16.0;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context);
    final side = max(0.0, (screen.size.width - maxWidth) / 2) + margin;
    return CustomScrollView(
      // The number keyboard of an iPhone has no key that closes it.
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            max(side, screen.padding.left + margin),
            screen.padding.top + 12,
            max(side, screen.padding.right + margin),
            screen.padding.bottom + 24,
          ),
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverToBoxAdapter(child: _header(context)),
              ...slivers,
            ],
          ),
        ),
      ],
    );
  }

  Widget _header(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final name = Semantics(
      header: true,
      child: Text(title, style: text.headlineMedium),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (overline case final overline?)
            Text(overline, style: text.bodySmall),
          Row(
            children: [
              Expanded(
                child: backLabel == null
                    ? name
                    : Align(
                        alignment: Alignment.centerLeft,
                        child: _BackLink(backLabel!),
                      ),
              ),
              ...actions,
              const LanguageButton(),
            ],
          ),
          if (backLabel != null) name,
          const SizedBox(height: 6),
          const SyncBadge(),
        ],
      ),
    );
  }
}

class _BackLink extends StatelessWidget {
  const _BackLink(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => Navigator.maybePop(context),
    icon: const Icon(Icons.chevron_left, size: 24),
    label: Text(label),
  );
}

/// Cards of an [AppPage] one under another.
class CardList extends StatelessWidget {
  const CardList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SliverList.separated(
    itemCount: children.length,
    itemBuilder: (_, index) => children[index],
    separatorBuilder: (_, _) => const SizedBox(height: 12),
  );
}
