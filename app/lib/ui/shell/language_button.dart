import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'language.dart';

/// Switches to the other language and is named in it, so that a person who
/// cannot read the current one finds the button.
class LanguageButton extends ConsumerWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final other = l10n.localeName == 'kk' ? 'ru' : 'kk';
    return TextButton(
      onPressed: () => ref.read(languageProvider.notifier).choose(other),
      child: Text(
        l10n.languageSwitch,
        semanticsLabel: l10n.languageSwitchLabel,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}
