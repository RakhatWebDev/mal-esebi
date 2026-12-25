import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';

const _brandColor = Color(0xFF1F6B3A);

class MalEsebiApp extends StatelessWidget {
  const MalEsebiApp({super.key, this.locale});

  /// Overrides the phone language; null follows the phone.
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      localeResolutionCallback: (phone, supported) => supported.firstWhere(
        (l) => l.languageCode == phone?.languageCode,
        orElse: () => const Locale('ru'),
      ),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: _brandColor),
      ),
      home: const _StartScreen(),
    );
  }
}

class _StartScreen extends StatelessWidget {
  const _StartScreen();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.appTitle, style: text.headlineLarge),
            Text(l10n.appTagline, style: text.bodyLarge),
          ],
        ),
      ),
    );
  }
}
