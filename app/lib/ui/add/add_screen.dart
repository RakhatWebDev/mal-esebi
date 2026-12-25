import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../shell/app_page.dart';

class AddScreen extends StatelessWidget {
  const AddScreen({super.key, this.many = false});

  /// Opens the form for a whole group.
  final bool many;

  @override
  Widget build(BuildContext context) =>
      AppPage(title: AppLocalizations.of(context).addTitle);
}
