import 'dart:async';
import 'dart:io';

import 'package:app/data/local/browser_storage.dart';
import 'package:app/data/local/local_farm.dart';
import 'package:app/data/providers.dart';
import 'package:app/data/remote/auth_client.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/start.dart';
import 'package:app/ui/common/animal_row.dart';
import 'package:app/ui/common/farm_data.dart';
import 'package:app/ui/today/today_screen.dart';
import 'package:connectivity_plus_platform_interface/connectivity_plus_platform_interface.dart';
import 'package:drift/drift.dart'
    show
        ApplyInterceptor,
        LazyDatabase,
        QueryExecutor,
        QueryInterceptor,
        Value,
        driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import 'sync/fake_connectivity.dart';
import 'sync/test_client.dart';
import 'ui/form_actions.dart';
import 'ui/pump_app.dart';

void main() {
  final l10n = texts('ru');

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    ConnectivityPlatform.instance = FakeConnectivity();
  });

  /// [server] is null in an app that was built without a server.
  Future<void> startApp(
    WidgetTester tester,
    AppDatabase Function() openDatabase, {
    SupabaseClient? server,
  }) async {
    usePhone(tester);
    await start(
      openDatabase,
      connect: () async => server == null ? null : AuthClient(server),
    );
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
    final server = testClient((_) => fail('Nothing to ask the server'));

    await startApp(tester, () => db, server: server);
    expect(find.text(l10n.startTitle), findsOneWidget);
    await pressText(tester, l10n.startLater);
    expect(find.byType(TodayScreen), findsOneWidget);
    await leaveApp(tester);

    await startApp(tester, () => db, server: server);
    expect(find.byType(TodayScreen), findsOneWidget);
    await leaveApp(tester);
  });

  testWidgets('shows the animals of other phones and stops with the app', (
    tester,
  ) async {
    final db = AppDatabase(NativeDatabase.memory());
    await LocalFarm.open(db, farmName: 'Ақжол');
    await db
        .update(db.syncStates)
        .write(const SyncStatesCompanion(userId: Value('user')));
    final farm = await db.select(db.farms).getSingle();
    final cow = Animal(
      id: newId(),
      farmId: farm.id,
      tag: '0412',
      species: Species.cattle,
      sex: Sex.female,
      updatedAt: DateTime.utc(2026, 12, 25),
    );
    var requests = 0;
    final server = testClient((_) {
      requests++;
      return jsonResponse(
        PullResponse(
          serverSeq: 1,
          hasMore: false,
          farm: farm,
          members: const [],
          animals: [cow],
          weighings: const [],
          photos: const [],
        ).toJson(),
      );
    });
    await restoreSession(server);

    await startApp(tester, () => db, server: server);
    await openTab(tester, l10n.tabHerd);
    for (var i = 0; i < 100 && find.text('0412').evaluate().isEmpty; i++) {
      // The library reads the answer in an isolate, not in the fake time.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pumpAndSettle();
    }
    expect(find.byType(AnimalRow), findsOneWidget);
    expect(find.text(l10n.syncSaved), findsOneWidget);
    expect(requests, 1);

    await leaveApp(tester);
    await tester.pump(const Duration(minutes: 10));
    expect(requests, 1);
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

  testWidgets('asks for a newer app when that one has saved the records', (
    tester,
  ) async {
    await startApp(
      tester,
      () => AppDatabase(
        NativeDatabase.memory(setup: (raw) => raw.userVersion = 1000),
      ),
    );
    expect(find.text(l10n.oldAppTitle), findsOneWidget);
    expect(find.text(l10n.oldAppHint), findsOneWidget);
    expect(find.text(l10n.openFailedRetry), findsNothing);
  });

  testWidgets('says when the records open slowly and then shows them', (
    tester,
  ) async {
    final opened = Completer<QueryExecutor>();
    usePhone(tester);
    final started = start(
      () => AppDatabase(LazyDatabase(() => opened.future)),
      connect: () async => null,
    );
    await tester.pump(const Duration(seconds: 9));
    expect(find.text(l10n.openSlowTitle), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text(l10n.openSlowTitle), findsOneWidget);
    expect(find.text(l10n.openSlowHint), findsOneWidget);

    opened.complete(NativeDatabase.memory());
    await started;
    await tester.pumpAndSettle();
    expect(find.text(l10n.openSlowTitle), findsNothing);
    expect(find.text(l10n.emptyTitle), findsOneWidget);
    await leaveApp(tester);
  });

  testWidgets('loads the page again when it does not open at all', (
    tester,
  ) async {
    var reloads = 0;
    usePhone(tester);
    unawaited(
      start(
        () =>
            AppDatabase(LazyDatabase(() => Completer<QueryExecutor>().future)),
        connect: () async => null,
        reload: () => reloads++,
      ),
    );
    await tester.pump(const Duration(seconds: 11));
    await tester.pump();
    await tester.tap(find.text(l10n.openFailedRetry));
    expect(reloads, 1);
  });

  testWidgets('loads the page again when the records are lost on return', (
    tester,
  ) async {
    var reloads = 0;
    final files = _Files();
    usePhone(tester);
    await start(
      () => AppDatabase(NativeDatabase.memory().interceptWith(files)),
      connect: () async => null,
      reload: () => reloads++,
    );
    await tester.pumpAndSettle();
    Future<void> lookAway() async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }

    await lookAway();
    expect(reloads, 0);
    files.areLost = true;
    await lookAway();
    expect(reloads, 1);
    await leaveApp(tester);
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

class _Files extends QueryInterceptor {
  bool areLost = false;

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) => areLost
      ? Future.error(StateError('disk I/O error'))
      : super.runSelect(executor, statement, args);
}

base class _BlockedPreferences extends InMemorySharedPreferencesAsync {
  _BlockedPreferences() : super.empty();

  @override
  Future<String?> getString(String key, SharedPreferencesOptions options) =>
      throw StateError('storage is blocked');
}
