import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'ui/common/theme.dart';
import 'ui/shell/keyboard_bar.dart';
import 'ui/shell/language.dart';
import 'ui/shell/router.dart';

class MalEsebiApp extends ConsumerWidget {
  const MalEsebiApp({super.key, this.problem});

  /// Shown instead of the screens when there is no data for them.
  final Widget? problem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: ref.watch(languageProvider),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      localeResolutionCallback: (phone, _) => phoneLanguage(phone),
      routerConfig: ref.watch(routerProvider),
      builder: (_, screens) => AboveKeyboardBar(child: problem ?? screens!),
    );
  }
}
