import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../shell/language.dart';
import 'section_card.dart';

class LanguageCard extends ConsumerWidget {
  const LanguageCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Each language names the other one.
    final kazakh = lookupAppLocalizations(const Locale('ru'));
    final russian = lookupAppLocalizations(const Locale('kk'));
    return SectionCard(
      title: l10n.settingsLanguage,
      children: [
        SegmentedButton<String>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(minimumSize: const Size(48, 48)),
          segments: [
            for (final (code, name) in [('kk', kazakh), ('ru', russian)])
              ButtonSegment(
                value: code,
                label: Text(
                  name.languageSwitch,
                  semanticsLabel: name.languageSwitchLabel,
                ),
              ),
          ],
          selected: {l10n.localeName},
          onSelectionChanged: (chosen) =>
              ref.read(languageProvider.notifier).choose(chosen.single),
        ),
      ],
    );
  }
}
