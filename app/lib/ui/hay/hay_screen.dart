import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../shell/app_page.dart';

class HayScreen extends StatelessWidget {
  const HayScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      AppPage(title: AppLocalizations.of(context).hayTitle);
}
