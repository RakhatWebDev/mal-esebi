import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import 'app.dart';
import 'data/local/browser_storage.dart';
import 'data/local/local_farm.dart';
import 'data/providers.dart';
import 'data/remote/auth_client.dart';
import 'data/schema/app_database.dart';
import 'data/services/local_only_sync_service.dart';
import 'data/services/no_lidar_weigh_service.dart';
import 'data/services/sync_service.dart';
import 'l10n/app_localizations.dart';
import 'sync/farm_sync.dart';
import 'sync/sync_api.dart';
import 'sync/sync_store.dart';
import 'sync/wake_ups.dart';
import 'ui/onboarding/first_start.dart';
import 'ui/shell/language.dart';
import 'ui/shell/reload_page.dart';
import 'ui/shell/start_problem.dart';

/// Shows the app with the data saved on this phone, or says why the data cannot
/// be opened.
///
/// [reload] loads the page of the app again. Only a browser has one.
Future<void> start(
  AppDatabase Function() openDatabase, {
  Future<AuthClient?> Function() connect = connectAuth,
  VoidCallback? reload = reloadPage,
}) async {
  final saved = await readSavedLanguage();
  final language = saved == null
      ? phoneLanguage(WidgetsBinding.instance.platformDispatcher.locale)
      : Locale(saved);

  Timer? slow;
  void show(Widget app, [List<Override> overrides = const []]) {
    slow?.cancel();
    runApp(
      ProviderScope(
        // Another start may have other overrides, which one scope does not
        // allow.
        key: UniqueKey(),
        overrides: [
          savedLanguageProvider.overrideWithValue(saved),
          ...overrides,
        ],
        child: app,
      ),
    );
  }

  // A browser that cannot start the database may say nothing at all.
  slow = Timer(
    const Duration(seconds: 10),
    () => show(MalEsebiApp(problem: StartProblem.slow(onRetry: reload))),
  );
  final db = openDatabase();
  try {
    final farm = await LocalFarm.open(
      db,
      farmName: lookupAppLocalizations(language).settingsFarm,
    );
    if (reload != null) _reloadWhenLost(db, reload);
    final auth = await _connectOrNull(connect);
    final membership = auth == null ? null : farm.membership(auth);
    show(const MalEsebiApp(), [
      ...farm.overrides,
      farmMembershipProvider.overrideWithValue(membership),
      firstStartProvider.overrideWithValue(
        membership != null &&
            !await farm.isOnServer() &&
            !await wasStartPostponed(),
      ),
      if (auth == null)
        syncServiceProvider.overrideWithValue(const LocalOnlySyncService())
      else
        syncServiceProvider.overrideWith((ref) => _syncWith(auth, db, ref)),
      lidarWeighServiceProvider.overrideWithValue(const NoLidarWeighService()),
    ]);
  } on NoStorageException {
    show(const MalEsebiApp(problem: StartProblem.noStorage()));
  } catch (error, stack) {
    if (db.savedByNewerApp) {
      return show(const MalEsebiApp(problem: StartProblem.oldApp()));
    }
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    show(
      MalEsebiApp(
        problem: StartProblem.failed(
          error: error,
          onRetry:
              reload ??
              () => db
                  .close()
                  // Closing a database that never opened repeats its error.
                  .catchError((_) {})
                  .whenComplete(() => start(openDatabase, connect: connect)),
        ),
      ),
    );
  }
}

/// Reads the records whenever the person comes back to the app. When that fails,
/// loads the page again.
///
/// While nobody looks at the app, an iPhone may stop the process of the browser
/// that opens its files. The app gets them back only in a new page:
/// https://bugs.webkit.org/show_bug.cgi?id=230805
void _reloadWhenLost(AppDatabase db, VoidCallback reload) {
  AppLifecycleListener(
    onShow: () async {
      try {
        await db.customSelect('SELECT 1 FROM sqlite_schema').get();
      } catch (_) {
        reload();
      }
    },
  );
}

/// Works from the first screen with the badge until the app is closed.
SyncService _syncWith(AuthClient auth, AppDatabase db, Ref ref) {
  final sync = FarmSync(
    SyncStore(db),
    ServerSyncApi(auth.client),
    wakeUps: watchWakeUps(),
  );
  ref.onDispose(sync.dispose);
  return sync;
}

/// The records on the phone must open even if the connection to the server
/// cannot be set up.
Future<AuthClient?> _connectOrNull(
  Future<AuthClient?> Function() connect,
) async {
  try {
    return await connect();
  } catch (error, stack) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    return null;
  }
}
