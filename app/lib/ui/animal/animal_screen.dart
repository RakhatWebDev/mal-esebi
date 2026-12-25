import 'package:flutter/widgets.dart';

import '../../l10n/app_localizations.dart';
import '../shell/app_page.dart';

class AnimalScreen extends StatelessWidget {
  const AnimalScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppPage(title: '', backLabel: l10n.animalBackToHerd);
  }
}
