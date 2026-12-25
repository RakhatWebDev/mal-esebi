import 'package:material_ui/material_ui.dart';

import '../shell/app_page.dart';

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
