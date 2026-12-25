import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../shell/app_page.dart';

class HerdScreen extends StatelessWidget {
  const HerdScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      AppPage(title: AppLocalizations.of(context).tabHerd);
}
