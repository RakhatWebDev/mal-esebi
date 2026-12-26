import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/models/models.dart';

/// The two calls of the exchange with the server, see `contracts/README.md`.
///
/// They throw [NotAMemberException] when a new try cannot help, and any other
/// exception when it can: no network, a server that is busy.
abstract interface class SyncApi {
  Future<PushResponse> push(PushRequest request);

  Future<PullResponse> pull(PullRequest request);
}

/// The person was removed from the farm, or the server no longer knows this
/// phone.
class NotAMemberException implements Exception {
  const NotAMemberException();

  @override
  String toString() => 'This phone has no access to the farm';
}

/// Calls the functions in `backend/supabase/functions`.
class ServerSyncApi implements SyncApi {
  ServerSyncApi(this._client, {this.timeout = const Duration(seconds: 60)});

  final SupabaseClient _client;

  /// Enough for one request on a very slow network, because their size is
  /// limited on both sides.
  final Duration timeout;

  @override
  Future<PushResponse> push(PushRequest request) async =>
      PushResponse.fromJson(await _call('sync_push', request.toJson()));

  @override
  Future<PullResponse> pull(PullRequest request) async =>
      PullResponse.fromJson(await _call('sync_pull', request.toJson()));

  Future<Map<String, dynamic>> _call(
    String function,
    Map<String, dynamic> body,
  ) async {
    // The library would send the request without a user.
    if (_client.auth.currentSession == null) throw const NotAMemberException();
    final abort = Completer<void>();
    try {
      final response = await _client.functions
          .invoke(function, body: body, abortSignal: abort.future)
          .timeout(timeout);
      return response.data as Map<String, dynamic>;
    } on TimeoutException {
      abort.complete();
      rethrow;
    } on FunctionException catch (error) {
      if (error case FunctionException(
        status: 403,
        details: {'error': 'forbidden'},
      )) {
        throw const NotAMemberException();
      }
      rethrow;
    }
  }
}
