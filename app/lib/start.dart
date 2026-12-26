import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import 'app.dart';
import 'data/local/local_farm.dart';
import 'data/local/open_database.dart';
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
import 'ui/shell/start_problem.dart';

/// Shows the app with the data saved on this phone, or says why the data cannot
/// be opened.
Future<void> start(
  AppDatabase Function() openDatabase, {
  Future<AuthClient?> Function() connect = connectAuth,
}) async {
  final saved = await readSavedLanguage();
  final language = saved == null
      ? phoneLanguage(WidgetsBinding.instance.platformDispatcher.locale)
      : Locale(saved);

  void show(Widget app, [List<Override> overrides = const []]) => runApp(
    ProviderScope(
      // Another start may have other overrides, which one scope does not allow.
      key: UniqueKey(),
      overrides: [savedLanguageProvider.overrideWithValue(saved), ...overrides],
      child: app,
    ),
  );

  final db = openDatabase();
  try {
    final farm = await LocalFarm.open(
      db,
      farmName: lookupAppLocalizations(language).settingsFarm,
    );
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
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    show(
      MalEsebiApp(
        problem: StartProblem.failed(
          error: error,
          onRetry: () => db
              .close()
              // Closing a database that never opened repeats its error.
              .catchError((_) {})
              .whenComplete(() => start(openDatabase, connect: connect)),
        ),
      ),
    );
  }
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
