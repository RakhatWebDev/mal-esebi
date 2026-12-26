import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/models/models.dart';

/// Opens the connection to the server and restores the saved sign-in. Works
/// without a network. Null when the app was built without a server address:
/// then all data stays on the phone.
///
/// The address and the key come from `--dart-define`. The publishable key is
/// not a secret: access is decided by the rules in the database.
Future<AuthClient?> connectAuth({
  String url = const String.fromEnvironment('SUPABASE_URL'),
  String publishableKey = const String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  ),
  http.Client? httpClient,
  Duration timeout = AuthClient.defaultTimeout,
}) async {
  if (url.isEmpty || publishableKey.isEmpty) return null;
  final supabase = await Supabase.initialize(
    url: url,
    publishableKey: publishableKey,
    httpClient: _SessionKeeper(httpClient ?? http.Client()),
    // Nobody signs in through a link.
    authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
  );
  return AuthClient(supabase.client, timeout: timeout);
}

/// Who is using this phone and which farm they belong to.
///
/// There is no login or password: the server gives the phone an account of its
/// own, and the session is kept on the phone. Every method throws
/// [AuthFailure] when it cannot do its job.
class AuthClient {
  AuthClient(this.client, {this.timeout = defaultTimeout});

  /// Long enough for a weak signal in the steppe.
  static const defaultTimeout = Duration(seconds: 30);

  /// The connection that carries the sign-in, for the exchange of records.
  final SupabaseClient client;
  final Duration timeout;
  Future<void>? _signingIn;

  /// Null until the first [signIn].
  String? get userId => client.auth.currentUser?.id;

  /// Creates an account for this phone, if there is none yet. Other methods
  /// call it themselves.
  ///
  /// If the server has deleted the old account, the new one has no farm, and
  /// only [useRecoveryKey] brings it back.
  Future<void> signIn() async {
    if (client.auth.currentSession != null) return;
    // A request that ran out of time can still succeed, so the next call waits
    // for the same one. Of two accounts the phone would keep the later, and the
    // farm could belong to the other.
    final request = _signingIn ??= client.auth.signInAnonymously().whenComplete(
      () => _signingIn = null,
    );
    await _guard(() => request);
  }

  /// Registers the farm of this phone and makes the user its owner. The answer
  /// has the code for workers. Safe to repeat after a failure.
  Future<Farm> createFarm(Farm farm, {String? displayName}) async {
    final row = await _call('create_farm', {
      'p_id': farm.id,
      'p_name': farm.name,
      'p_region': farm.region,
      'p_display_name': displayName,
    });
    return Farm.fromJson(row as Map<String, dynamic>);
  }

  /// Joins a farm as a worker. Null when there is no farm with this code.
  ///
  /// With [only], the id of a farm, the code of another farm just tells which
  /// one it is, and the person does not get into it.
  Future<Farm?> joinFarm(
    String code, {
    String? displayName,
    String? only,
  }) async {
    final rows = await _call('join_farm', {
      'p_code': code,
      'p_display_name': displayName,
      'p_only_farm': only,
    });
    return _farms(rows).firstOrNull;
  }

  /// Replaces the code of the farm and returns the new one. Owner only.
  Future<String> changeJoinCode(String farmId) async =>
      await _call('change_join_code', {'p_farm_id': farmId}) as String;

  /// Closes the farm to a worker and returns its new code. Owner only.
  Future<String> removeMember(String farmId, String userId) async =>
      await _call('remove_member', {'p_farm_id': farmId, 'p_user_id': userId})
          as String;

  /// A key that opens the farm on another phone. The previous key stops
  /// working. The server cannot show the key again.
  Future<String> createRecoveryKey() async =>
      await _call('create_recovery_key') as String;

  /// Moves the farms of a lost phone to this one, and the lost phone loses
  /// access. Empty when the key is wrong.
  Future<List<Farm>> useRecoveryKey(String key) async =>
      _farms(await _call('use_recovery_key', {'p_key': key}));

  List<Farm> _farms(Object? rows) => [
    for (final row in rows! as List<dynamic>)
      Farm.fromJson(row as Map<String, dynamic>),
  ];

  Future<Object?> _call(String function, [Map<String, Object?>? params]) async {
    await signIn();
    return _guard(() => client.rpc<Object?>(function, params: params));
  }

  Future<T> _guard<T>(Future<T> Function() request) async {
    try {
      return await request().timeout(timeout);
    } on Exception catch (error) {
      throw AuthFailure(_kindOf(error), error);
    }
  }

  AuthFailureKind _kindOf(Exception error) => switch (error) {
    http.ClientException() ||
    TimeoutException() ||
    AuthRetryableFetchException() => AuthFailureKind.network,
    PostgrestException(code: 'PT429') ||
    AuthException(statusCode: '429') => AuthFailureKind.tooManyAttempts,
    PostgrestException(code: '42501') => AuthFailureKind.forbidden,
    _ => AuthFailureKind.unknown,
  };
}

enum AuthFailureKind { network, tooManyAttempts, forbidden, unknown }

class AuthFailure implements Exception {
  const AuthFailure(this.kind, this.cause);

  final AuthFailureKind kind;
  final Object cause;

  @override
  String toString() => 'AuthFailure(${kind.name}): $cause';
}

/// Keeps the phone signed in when a refresh of the session is refused for a
/// passing reason.
///
/// The library deletes the session after any refusal below 500, and with it the
/// only way into the farm. But the server answers 400 when the session is
/// really gone. The rest, such as 429 or a page of a proxy, is turned into a
/// network error, and after that the library tries again.
class _SessionKeeper extends http.BaseClient {
  _SessionKeeper(this._inner);

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    final status = response.statusCode;
    if (request.url.path.endsWith('/auth/v1/token') &&
        status >= 300 &&
        status != 400) {
      await response.stream.drain<void>();
      throw http.ClientException('Status $status', request.url);
    }
    return response;
  }
}
