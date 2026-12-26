import 'dart:io';

import 'package:app/data/remote/auth_client.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/start.dart';
import 'package:connectivity_plus_platform_interface/connectivity_plus_platform_interface.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../sync/fake_connectivity.dart';
import '../ui/pump_app.dart';

/// A phone with the whole app, its own records and its own account on the
/// server that `make test-server` starts.
///
/// There is one screen for all phones of a test, so [open] puts the app of this
/// phone in the place of the other one.
class Phone {
  final _db = AppDatabase(NativeDatabase.memory());
  final _preferences = InMemorySharedPreferencesAsync.empty();

  /// For questions to the server that screens do not ask.
  final auth = AuthClient(
    SupabaseClient(
      Platform.environment['API_URL']!,
      Platform.environment['PUBLISHABLE_KEY']!,
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    ),
  );

  Future<Farm> get farm => _db.select(_db.farms).getSingle();

  Future<void> open(WidgetTester tester) async {
    usePhone(tester);
    await tester.pumpWidget(const SizedBox());
    SharedPreferencesAsyncPlatform.instance = _preferences;
    ConnectivityPlatform.instance = FakeConnectivity();
    await start(() => _db, connect: () async => auth);
    await tester.pumpAndSettle();
  }

  Future<void> dispose() => _db.close();
}

/// Shows frames until the server has answered and [isDone].
Future<void> waitUntil(
  WidgetTester tester,
  String reason,
  bool Function() isDone,
) async {
  final end = DateTime.now().add(const Duration(seconds: 15));
  while (!isDone()) {
    if (DateTime.now().isAfter(end)) fail('Waited in vain: $reason');
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pumpAndSettle();
}

Future<void> waitFor(WidgetTester tester, Finder finder) => waitUntil(
  tester,
  finder.describeMatch(Plurality.one),
  () => finder.evaluate().isNotEmpty,
);
