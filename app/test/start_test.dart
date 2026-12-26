import 'dart:io';

import 'package:app/data/local/open_database.dart';
import 'package:app/data/providers.dart';
import 'package:app/data/remote/auth_client.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/start.dart';
import 'package:app/ui/common/animal_row.dart';
import 'package:app/ui/common/farm_data.dart';
import 'package:app/ui/today/today_screen.dart';
import 'package:drift/drift.dart' show LazyDatabase, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'ui/form_actions.dart';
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

  /// Lets the database finish: it closes queries in a timer.
  Future<void> leaveApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  }

  testWidgets('animals are there after the app is started again', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('mal_esebi');
    addTearDown(() => dir.deleteSync(recursive: true));
    AppDatabase open() =>
        AppDatabase(NativeDatabase(File('${dir.path}/db.sqlite')));

    await startApp(tester, open);
    expect(find.text(l10n.syncLocalOnly), findsOneWidget);
    await tester.tap(find.text(l10n.emptyAddExamples));
    await tester.pumpAndSettle();
    expect(find.text(l10n.emptyTitle), findsNothing);
    await leaveApp(tester);

    await startApp(tester, open);
    await openTab(tester, l10n.tabHerd);
    expect(find.byType(AnimalRow), findsWidgets);
    await leaveApp(tester);
  });

  testWidgets('creates a farm with a name and offers no photo', (tester) async {
    await startApp(tester, () => AppDatabase(NativeDatabase.memory()));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(TodayScreen)),
    );
    expect(container.read(farmProvider).requireValue.name, l10n.settingsFarm);
    expect(
      await container.read(lidarWeighServiceProvider).isSupported(),
      isFalse,
    );
    await leaveApp(tester);
  });

  testWidgets('starts in the language chosen earlier', (tester) async {
    await SharedPreferencesAsync().setString('language', 'kk');
    await startApp(tester, () => AppDatabase(NativeDatabase.memory()));
    expect(tab(texts('kk').tabToday), findsOneWidget);
    await leaveApp(tester);
  });

  testWidgets('offers to create a farm until «Позже» is pressed', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    Future<void> startWithServer() async {
      usePhone(tester);
      await start(() => db, connect: () async => _Server());
      await tester.pumpAndSettle();
    }

    await startWithServer();
    expect(find.text(l10n.startTitle), findsOneWidget);
    await pressText(tester, l10n.startLater);
    expect(find.byType(TodayScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    await startWithServer();
    expect(find.byType(TodayScreen), findsOneWidget);
    await leaveApp(tester);
  });

  testWidgets('works on its own when the server cannot be set up', (
    tester,
  ) async {
    usePhone(tester);
    await start(
      () => AppDatabase(NativeDatabase.memory()),
      connect: () => throw StateError('broken sign-in'),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isStateError);
    expect(find.byType(TodayScreen), findsOneWidget);
    await leaveApp(tester);
  });

  testWidgets('says when the browser cannot store data', (tester) async {
    // Such a browser also refuses to read the saved language.
    SharedPreferencesAsyncPlatform.instance = _BlockedPreferences();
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
    await leaveApp(tester);
  });
}

/// Nothing in these tests asks it.
class _Server implements AuthClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

base class _BlockedPreferences extends InMemorySharedPreferencesAsync {
  _BlockedPreferences() : super.empty();

  @override
  Future<String?> getString(String key, SharedPreferencesOptions options) =>
      throw StateError('storage is blocked');
}
