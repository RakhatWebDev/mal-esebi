import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A connection to a server that [answer] plays.
SupabaseClient testClient(
  FutureOr<http.Response> Function(http.Request request) answer,
) => SupabaseClient(
  'http://server.test',
  'sb_publishable_key',
  authOptions: const AuthClientOptions(
    autoRefreshToken: false,
    authFlowType: AuthFlowType.implicit,
  ),
  httpClient: MockClient((request) async {
    final response = await answer(request);
    return http.Response.bytes(
      response.bodyBytes,
      response.statusCode,
      headers: {'content-type': 'application/json; charset=utf-8'},
      request: request,
    );
  }),
);

http.Response jsonResponse(Object? body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status);

/// Gives [client] a session that the phone has kept, without a request.
Future<void> restoreSession(SupabaseClient client) {
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  final exp = DateTime.now().add(const Duration(hours: 1));
  final claims = {'sub': 'user', 'exp': exp.millisecondsSinceEpoch ~/ 1000};
  return client.auth.recoverSession(
    jsonEncode({
      'access_token': '${part({'alg': 'HS256'})}.${part(claims)}.c2ln',
      'token_type': 'bearer',
      'expires_in': 3600,
      'refresh_token': 'refresh',
      'user': {
        'id': 'user',
        'aud': 'authenticated',
        'app_metadata': <String, Object>{},
        'user_metadata': <String, Object>{},
        'created_at': '2026-12-25T05:00:00Z',
      },
    }),
  );
}
