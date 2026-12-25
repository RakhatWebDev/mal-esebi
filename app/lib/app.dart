import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'ui/common/theme.dart';
import 'ui/shell/language.dart';
import 'ui/shell/router.dart';

class MalEsebiApp extends ConsumerWidget {
  const MalEsebiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: ref.watch(languageProvider),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      localeResolutionCallback: (phone, supported) => supported.firstWhere(
        (l) => l.languageCode == phone?.languageCode,
        orElse: () => const Locale('ru'),
      ),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
