import 'package:app/data/local/open_database.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/start.dart';
import 'package:app/ui/common/animal_row.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;

import 'ui/pump_app.dart';

void main() {
  final l10n = texts('ru');

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<void> startApp(
    WidgetTester tester,
    AppDatabase Function() openDatabase,
  ) async {
    usePhone(tester);
    await start(openDatabase);
    await tester.pumpAndSettle();
  }

  AppDatabase broken(Object error) =>
      AppDatabase(LazyDatabase(() => throw error));

  testWidgets('animals are there after the app is started again', (
    tester,
  ) async {
    final file = sqlite3.openInMemory();
    addTearDown(file.close);
    AppDatabase open() =>
        AppDatabase(NativeDatabase.opened(file, closeUnderlyingOnClose: false));

    await startApp(tester, open);
    expect(find.text(l10n.syncLocalOnly), findsOneWidget);
    await tester.tap(find.text(l10n.emptyAddExamples));
    await tester.pumpAndSettle();
    expect(find.text(l10n.emptyTitle), findsNothing);

    await startApp(tester, open);
    await openTab(tester, l10n.tabHerd);
    expect(find.byType(AnimalRow), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('starts in the language chosen earlier', (tester) async {
    await SharedPreferencesAsync().setString('language', 'kk');
    await startApp(tester, () => AppDatabase(NativeDatabase.memory()));
    expect(tab(texts('kk').tabToday), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('says when the browser cannot store data', (tester) async {
    await startApp(tester, () => broken(const NoStorageException()));
    expect(find.text(l10n.noStorageTitle), findsOneWidget);
    expect(find.text(l10n.noStorageHint), findsOneWidget);
    expect(find.text(l10n.openFailedRetry), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('says why the records cannot be opened and tries again', (
    tester,
  ) async {
    var works = false;
    await startApp(
      tester,
      () => works
          ? AppDatabase(NativeDatabase.memory())
          : broken(StateError('disk is full')),
    );
    expect(tester.takeException(), isStateError);
    expect(find.text(l10n.openFailedTitle), findsOneWidget);
    expect(find.text(l10n.openFailedHint), findsOneWidget);
    expect(find.textContaining('disk is full'), findsOneWidget);

    works = true;
    await tester.tap(find.text(l10n.openFailedRetry));
    await tester.pumpAndSettle();
    expect(find.text(l10n.emptyTitle), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
