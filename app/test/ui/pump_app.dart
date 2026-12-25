import 'package:app/app.dart';
import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/common/theme.dart';
import 'package:app/ui/shell/app_bottom_bar.dart';
import 'package:app/ui/shell/language.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const iPhonePro = Size(393, 852);

/// Starts the whole app on a phone of the given [size].
///
/// [language] is the choice saved earlier with the header button.
Future<FakeFarm> pumpApp(
  WidgetTester tester, {
  String? language = 'ru',
  Size size = iPhonePro,
  double textScale = 1,
  FakeFarm? farm,
}) async {
  final data = farm ?? FakeFarm();
  _usePhone(tester, size, textScale);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...data.overrides,
        savedLanguageProvider.overrideWithValue(language),
      ],
      child: const MalEsebiApp(),
    ),
  );
  await tester.pumpAndSettle();
  return data;
}

/// Shows one widget with the theme and the texts of the app.
Future<void> pumpWidgetInApp(
  WidgetTester tester,
  Widget child, {
  String language = 'ru',
  Size size = iPhonePro,
}) async {
  _usePhone(tester, size, 1);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Center(child: child)),
    ),
  );
  await tester.pumpAndSettle();
}

void _usePhone(WidgetTester tester, Size size, double textScale) {
  tester.view
    ..devicePixelRatio = 2
    ..physicalSize = size * 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

AppLocalizations texts(String language) =>
    lookupAppLocalizations(Locale(language));

/// A button of the bottom bar.
Finder tab(String label) =>
    find.descendant(of: find.byType(AppBottomBar), matching: find.text(label));

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(tab(label));
  await tester.pumpAndSettle();
}
