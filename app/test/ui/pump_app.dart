import 'package:app/app.dart';
import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/providers.dart';
import 'package:app/l10n/app_localizations.dart';
import 'package:app/ui/common/clock.dart';
import 'package:app/ui/common/farm_data.dart';
import 'package:app/ui/common/theme.dart';
import 'package:app/ui/onboarding/first_start.dart';
import 'package:app/ui/shell/app_bottom_bar.dart';
import 'package:app/ui/shell/language.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'sample_farm.dart';

const iPhonePro = Size(393, 852);

/// Starts the whole app on a phone of the given [size].
///
/// [firstStart] opens the screen that offers to create a farm or join one.
/// [language] is the choice saved earlier with the header button. [address]
/// opens a screen at once, as a browser does with a page that it loads again.
/// It is [noon] at the start, and `tester.pump(duration)` moves the time.
Future<FakeFarm> pumpApp(
  WidgetTester tester, {
  String? language = 'ru',
  Size size = iPhonePro,
  double textScale = 1,
  FakeFarm? farm,
  bool firstStart = false,
  String address = '/',
  List<Override> overrides = const [],
}) async {
  final data = farm ?? FakeFarm(now: () => noon);
  final start = tester.binding.clock.now();
  usePhone(tester, size: size, textScale: textScale);
  tester.platformDispatcher.defaultRouteNameTestValue = address;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...data.overrides,
        savedLanguageProvider.overrideWithValue(language),
        firstStartProvider.overrideWithValue(firstStart),
        clockProvider.overrideWithValue(
          () => noon.add(tester.binding.clock.now().difference(start)),
        ),
        ...overrides,
      ],
      child: const MalEsebiApp(),
    ),
  );
  await tester.pumpAndSettle();
  return data;
}

/// The farm is read a little later than it is asked for, as on a phone.
final lateFarm = farmProvider.overrideWith((ref) async* {
  final farm = ref.watch(farmRepositoryProvider);
  await Future<void>.delayed(const Duration(milliseconds: 100));
  yield* farm.watch();
});

/// Shows one widget with the theme and the texts of the app.
Future<void> pumpWidgetInApp(
  WidgetTester tester,
  Widget child, {
  String language = 'ru',
  Size size = iPhonePro,
  double textScale = 1,
}) async {
  usePhone(tester, size: size, textScale: textScale);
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

/// Gives the test the screen of a phone.
void usePhone(
  WidgetTester tester, {
  Size size = iPhonePro,
  double textScale = 1,
}) {
  tester.view
    ..devicePixelRatio = 2
    ..physicalSize = size * 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

/// Texts on the screen that did not fit and end with «…».
List<String> cutTexts(WidgetTester tester) => [
  for (final text in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  ))
    if (text.didExceedMaxLines) text.text.toPlainText(),
];

AppLocalizations texts(String language) =>
    lookupAppLocalizations(Locale(language));

/// A button of the bottom bar.
Finder tab(String label) =>
    find.descendant(of: find.byType(AppBottomBar), matching: find.text(label));

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(tab(label));
  await tester.pumpAndSettle();
}
