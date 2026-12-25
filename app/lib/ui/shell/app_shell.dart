import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'app_bottom_bar.dart';

/// Holds the open section and the bottom bar.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.sections});

  final StatefulNavigationShell sections;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _isToday,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) sections.goBranch(0);
      },
      child: Scaffold(
        extendBody: true,
        body: sections,
        bottomNavigationBar: AppBottomBar(
          current: sections.currentIndex,
          onOpen: (index) => _open(context, index),
        ),
      ),
    );
  }

  bool get _isToday => sections.currentIndex == 0;

  void _open(BuildContext context, int index) {
    void open() => sections.goBranch(
      index,
      // Pressing the open section returns to its first screen.
      initialLocation: index == sections.currentIndex,
    );
    // In a browser the Back button of the phone walks through the history.
    // Only «Сегодня» and the open section are kept there, so Back works as in
    // the installed app.
    if (_isToday) {
      open();
    } else {
      Router.neglect(context, open);
    }
  }
}
