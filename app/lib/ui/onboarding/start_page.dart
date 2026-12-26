import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../shell/app_page.dart';

/// Opens [route] of the app instead of the first start. A browser forgets it,
/// so that Back does not return there.
void leaveStart(BuildContext context, String route) =>
    Router.neglect(context, () => context.go(route));

/// A page of the first start. It has no bottom bar, because the app is not open
/// yet.
class StartPage extends StatelessWidget {
  const StartPage({
    super.key,
    required this.title,
    this.backLabel,
    required this.children,
  });

  final String title;
  final String? backLabel;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: AppPage(
      title: title,
      backLabel: backLabel,
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: children,
          ),
        ),
      ],
    ),
  );
}
