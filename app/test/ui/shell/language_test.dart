import 'package:app/ui/shell/language.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../pump_app.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  for (final (phone, chosen, shown) in [
    ('ru', null, 'ru'),
    ('kk', null, 'kk'),
    ('en', null, 'ru'),
    ('ru', 'kk', 'kk'),
    ('kk', 'ru', 'ru'),
  ]) {
    testWidgets('phone in $phone, chosen $chosen: the app is in $shown', (
      tester,
    ) async {
      tester.platformDispatcher.localesTestValue = [Locale(phone)];
      await pumpApp(tester, language: chosen);
      expect(tab(texts(shown).tabToday), findsOneWidget);
    });
  }

  testWidgets('the button in the header switches to the other language', (
    tester,
  ) async {
    await pumpApp(tester, language: 'ru');
    await tester.tap(find.text('ҚАЗ'));
    await tester.pumpAndSettle();
    expect(tab(texts('kk').tabToday), findsOneWidget);
    expect(tab(texts('ru').tabToday), findsNothing);

    await tester.tap(find.text('РУС'));
    await tester.pumpAndSettle();
    expect(tab(texts('ru').tabToday), findsOneWidget);
  });

  testWidgets('the choice is remembered', (tester) async {
    expect(await readSavedLanguage(), isNull);
    await pumpApp(tester, language: null);
    await tester.tap(find.text('ҚАЗ'));
    await tester.pumpAndSettle();
    expect(await readSavedLanguage(), 'kk');
  });

  test('an unknown saved language is ignored', () async {
    await SharedPreferencesAsync().setString('language', 'xx');
    expect(await readSavedLanguage(), isNull);
  });
}
