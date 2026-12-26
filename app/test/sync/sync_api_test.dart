import 'dart:async';
import 'dart:convert';

import 'package:app/domain/models/models.dart';
import 'package:app/sync/sync_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'test_client.dart';

const _farmId = '00000000-0000-7000-8000-000000000001';

void main() {
  late List<http.Request> requests;
  late FutureOr<http.Response> Function() onRequest;

  Future<ServerSyncApi> connect({
    bool signedIn = true,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    final client = testClient((request) {
      requests.add(request);
      return onRequest();
    });
    addTearDown(client.dispose);
    if (signedIn) await restoreSession(client);
    return ServerSyncApi(client, timeout: timeout);
  }

  const pullRequest = PullRequest(farmId: _farmId, since: 7);

  setUp(() => requests = []);

  test('sends changes as the signed-in user and reads the outcome', () async {
    final op = Op(
      opId: newId(),
      entity: OpEntity.animals,
      entityId: newId(),
      patch: const {'notes': 'Хромает'},
      clientTs: DateTime.utc(2026, 12, 25),
      deviceId: newId(),
    );
    onRequest = () => jsonResponse({
      'results': [
        {'op_id': op.opId, 'outcome': 'rejected', 'error': 'not_found'},
      ],
    });
    final request = PushRequest(farmId: _farmId, ops: [op]);
    final response = await (await connect()).push(request);
    expect(response.results.single.error, OpErrorCode.notFound);
    expect(requests.single.url.path, '/functions/v1/sync_push');
    expect(requests.single.headers['Authorization'], startsWith('Bearer ey'));
    expect(jsonDecode(requests.single.body), request.toJson());
  });

  test('asks for the rows changed since the last time', () async {
    onRequest = () => jsonResponse({
      'server_seq': 9,
      'has_more': false,
      'farm': Farm(
        id: _farmId,
        name: 'Ферма',
        createdAt: DateTime.utc(2026),
      ).toJson(),
      'members': <Object>[],
      'animals': <Object>[],
      'weighings': <Object>[],
      'photos': <Object>[],
      'hay_config': null,
    });
    final response = await (await connect()).pull(pullRequest);
    expect(response.serverSeq, 9);
    expect(response.farm.name, 'Ферма');
    expect(requests.single.url.path, '/functions/v1/sync_pull');
    expect(jsonDecode(requests.single.body), {'farm_id': _farmId, 'since': 7});
  });

  test('tells when the user is not in the farm', () async {
    onRequest = () => jsonResponse({'error': 'forbidden'}, 403);
    final api = await connect();
    await expectLater(
      api.pull(pullRequest),
      throwsA(isA<NotAMemberException>()),
    );
  });

  test('a page of a proxy does not mean that the user left the farm', () async {
    onRequest = () => http.Response('<html>Forbidden</html>', 403);
    final api = await connect();
    await expectLater(
      api.pull(pullRequest),
      throwsA(isNot(isA<NotAMemberException>())),
    );
  });

  test('without an account on the server there is no farm', () async {
    final api = await connect(signedIn: false);
    await expectLater(
      api.pull(pullRequest),
      throwsA(isA<NotAMemberException>()),
    );
    expect(requests, isEmpty);
  });

  test('gives up when the server does not answer', () async {
    onRequest = () => Completer<http.Response>().future;
    final api = await connect(timeout: const Duration(milliseconds: 20));
    await expectLater(api.pull(pullRequest), throwsA(isA<Exception>()));
  });
}
