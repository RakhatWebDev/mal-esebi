import 'dart:async';
import 'dart:convert';

import 'package:app/data/remote/auth_client.dart';
import 'package:app/domain/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

const _userId = '00000000-0000-4000-8000-000000000001';
const _farmId = '00000000-0000-7000-8000-000000000001';

const _farmRow = {
  'id': _farmId,
  'name': 'Farm',
  'region': 'Region',
  'join_code': 'TEST22',
  'settings': {
    'calf_until_months': 12,
    'steer_until_months': 24,
    'heifer_until_months': 30,
  },
  'field_ts': <String, String>{},
  'created_at': '2026-12-25T05:00:00.5+00:00',
};

/// What the server answers to a sign-in and to a refresh of the session.
String _session({Duration validFor = const Duration(hours: 1)}) => jsonEncode({
  'access_token': _jwt(validFor),
  'token_type': 'bearer',
  'expires_in': validFor.inSeconds,
  'refresh_token': 'refresh',
  'user': {
    'id': _userId,
    'aud': 'authenticated',
    'role': 'authenticated',
    'app_metadata': <String, Object>{},
    'user_metadata': <String, Object>{},
    'created_at': '2026-12-25T05:00:00Z',
    'is_anonymous': true,
  },
});

String _jwt(Duration validFor) {
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  final exp = DateTime.now().add(validFor).millisecondsSinceEpoch ~/ 1000;
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${part({'sub': _userId, 'exp': exp, 'role': 'authenticated'})}.c2ln';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response json(Object? body, [int status = 200]) =>
      http.Response(jsonEncode(body), status);

  late List<http.Request> requests;

  /// Answers to a new sign-in, to a refresh of an old one and to calls of
  /// database functions.
  late FutureOr<http.Response> Function() onSignUp;
  late FutureOr<http.Response> Function() onRefresh;
  late http.Response Function(String function) onCall;

  Iterable<String> paths() => requests.map((request) => request.url.path);

  Future<AuthClient> connect({
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final client = await connectAuth(
      url: 'http://server.test',
      publishableKey: 'key',
      timeout: timeout,
      httpClient: MockClient((request) async {
        requests.add(request);
        final answer = await switch (request.url.path) {
          '/auth/v1/signup' => onSignUp(),
          '/auth/v1/token' => onRefresh(),
          _ => onCall(request.url.pathSegments.last),
        };
        return http.Response.bytes(
          answer.bodyBytes,
          answer.statusCode,
          headers: {'content-type': 'application/json; charset=utf-8'},
          request: request,
        );
      }),
    );
    return client!;
  }

  /// The library saves the session without waiting for it, so the end of the
  /// app has to wait instead.
  Future<void> closeApp() async {
    await Supabase.instance.dispose();
    await pumpEventQueue();
  }

  /// The app was used, then closed for longer than a session lives.
  Future<void> usedLongAgo() async {
    onSignUp = () =>
        http.Response(_session(validFor: const Duration(seconds: -60)), 200);
    onRefresh = () => Completer<http.Response>().future;
    await (await connect()).signIn();
    await closeApp();
    requests.clear();
    onSignUp = () => http.Response(_session(), 200);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    requests = [];
    onSignUp = () => http.Response(_session(), 200);
    onRefresh = () => http.Response(_session(), 200);
    onCall = (_) => http.Response('[]', 200);
  });
  tearDown(closeApp);

  Matcher failsWith(AuthFailureKind kind) => throwsA(
    isA<AuthFailure>().having((failure) => failure.kind, 'kind', kind),
  );

  test('signs in without asking for anything, once', () async {
    final auth = await connect();
    expect(auth.userId, isNull);
    await Future.wait([auth.signIn(), auth.signIn()]);
    await auth.signIn();
    expect(auth.userId, _userId);
    expect(requests, hasLength(1));
  });

  test('stays signed in after a restart', () async {
    await (await connect()).signIn();
    await closeApp();
    requests.clear();
    final auth = await connect();
    expect(auth.userId, _userId);
    await auth.signIn();
    expect(requests, isEmpty);
  });

  test('a late answer does not leave the phone with two accounts', () async {
    final answer = Completer<http.Response>();
    onSignUp = () => answer.future;
    final auth = await connect(timeout: const Duration(milliseconds: 20));
    await expectLater(auth.signIn(), failsWith(AuthFailureKind.network));
    final again = auth.signIn();
    answer.complete(http.Response(_session(), 200));
    await again;
    expect(auth.userId, _userId);
    expect(requests, hasLength(1));
  });

  test('days without a network do not end the session', () async {
    await usedLongAgo();
    onRefresh = () => throw http.ClientException('No network');
    final auth = await connect(timeout: const Duration(seconds: 2));
    expect(auth.userId, _userId);
    onRefresh = () => http.Response(_session(), 200);
    expect(await auth.joinFarm('000000'), isNull);
    expect(auth.userId, _userId);
    expect(paths(), isNot(contains('/auth/v1/signup')));
  });

  for (final (reason, answer) in [
    (
      'too many requests',
      json({'code': 'over_request_rate_limit', 'msg': 'Slow down'}, 429),
    ),
    ('a page of a proxy', http.Response('<html>Forbidden</html>', 403)),
  ]) {
    test('$reason in answer to a refresh does not end the session', () async {
      await usedLongAgo();
      final refused = Completer<void>();
      onRefresh = () {
        if (refused.isCompleted) return http.Response(_session(), 200);
        refused.complete();
        return answer;
      };
      final auth = await connect();
      await refused.future;
      expect(await auth.joinFarm('000000'), isNull);
      expect(auth.userId, _userId);
      expect(paths(), isNot(contains('/auth/v1/signup')));
    });
  }

  test(
    'a session that the server has deleted gives way to a new one',
    () async {
      await usedLongAgo();
      onRefresh = () => json({
        'code': 'refresh_token_not_found',
        'msg': 'Invalid Refresh Token',
      }, 400);
      final auth = await connect();
      while (auth.userId != null) {
        await pumpEventQueue();
      }
      await auth.signIn();
      expect(auth.userId, _userId);
      expect(paths(), contains('/auth/v1/signup'));
    },
  );

  test('registers the farm of the phone under the same id', () async {
    onCall = (_) => json(_farmRow);
    final auth = await connect();
    final farm = await auth.createFarm(
      Farm(
        id: _farmId,
        name: 'Farm',
        region: 'Region',
        createdAt: DateTime.utc(2026),
      ),
      displayName: 'Owner',
    );
    expect(farm.joinCode, 'TEST22');
    expect(farm.createdAt, DateTime.utc(2026, 12, 25, 5, 0, 0, 500));
    expect(paths(), ['/auth/v1/signup', '/rest/v1/rpc/create_farm']);
    expect(jsonDecode(requests.last.body), {
      'p_id': _farmId,
      'p_name': 'Farm',
      'p_region': 'Region',
      'p_display_name': 'Owner',
    });
  });

  test('joins a farm by its code', () async {
    onCall = (_) => json([_farmRow]);
    final farm = await (await connect()).joinFarm(
      'test22',
      displayName: 'Worker',
      only: 'present farm',
    );
    expect(farm?.id, _farmId);
    expect(jsonDecode(requests.last.body), {
      'p_code': 'test22',
      'p_display_name': 'Worker',
      'p_only_farm': 'present farm',
    });
  });

  test('a wrong code gives no farm', () async {
    expect(await (await connect()).joinFarm('000000'), isNull);
  });

  test('changes the code', () async {
    onCall = (_) => json('NEW234');
    expect(await (await connect()).changeJoinCode(_farmId), 'NEW234');
  });

  test('removes a member and gives the new code', () async {
    onCall = (_) => json('NEW234');
    final auth = await connect();
    expect(await auth.removeMember(_farmId, _userId), 'NEW234');
    expect(paths().last, '/rest/v1/rpc/remove_member');
    expect(jsonDecode(requests.last.body), {
      'p_farm_id': _farmId,
      'p_user_id': _userId,
    });
  });

  test('gives a recovery key and uses it', () async {
    onCall = (function) =>
        function == 'create_recovery_key' ? json('KEY') : json([_farmRow]);
    final auth = await connect();
    expect(await auth.createRecoveryKey(), 'KEY');
    expect((await auth.useRecoveryKey('KEY')).single.id, _farmId);
  });

  test('explains why the server refused', () async {
    final auth = await connect();
    onCall = (_) => json({'code': 'PT429', 'message': 'Too many'}, 429);
    await expectLater(
      auth.joinFarm('000000'),
      failsWith(AuthFailureKind.tooManyAttempts),
    );
    onCall = (_) => json({'code': '42501', 'message': 'Only the owner'}, 403);
    await expectLater(
      auth.changeJoinCode(_farmId),
      failsWith(AuthFailureKind.forbidden),
    );
    onCall = (_) => json({'code': 'XX000', 'message': 'Oops'}, 500);
    await expectLater(
      auth.changeJoinCode(_farmId),
      failsWith(AuthFailureKind.unknown),
    );
  });

  test('tells that there is no network', () async {
    final auth = await connect();
    onCall = (_) => throw http.ClientException('Connection refused');
    await expectLater(
      auth.joinFarm('TEST22'),
      failsWith(AuthFailureKind.network),
    );
  });

  test('without a server address the app works on its own', () async {
    expect(await connectAuth(url: '', publishableKey: ''), isNull);
    await connect(); // For tearDown.
  });
}
