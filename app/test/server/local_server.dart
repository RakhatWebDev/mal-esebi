import 'dart:convert';
import 'dart:io';

import 'package:app/data/remote/auth_client.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/sync/sync_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// These tests need the server that `make test-server` starts. The two people come
// from backend/supabase/seed.sql.

Future<SupabaseClient> signInAsOwner() => _signIn('owner@example.com');

Future<SupabaseClient> signInAsWorker() => _signIn('worker@example.com');

Future<SupabaseClient> _signIn(String email) async {
  final client = SupabaseClient(
    Platform.environment['API_URL']!,
    Platform.environment['PUBLISHABLE_KEY']!,
    authOptions: const AuthClientOptions(
      autoRefreshToken: false,
      authFlowType: AuthFlowType.implicit,
    ),
  );
  await client.auth.signInWithPassword(email: email, password: 'password');
  return client;
}

/// Registers a new farm. [worker] joins it by code.
Future<Farm> createFarm(SupabaseClient owner, {SupabaseClient? worker}) async {
  final farm = await AuthClient(owner).createFarm(
    Farm(id: newId(), name: 'Ферма', createdAt: DateTime.now().toUtc()),
  );
  if (worker != null) await AuthClient(worker).joinFarm(farm.joinCode!);
  return farm;
}

/// Checks every message against the contract on its way.
class CheckedSyncApi implements SyncApi {
  CheckedSyncApi(SupabaseClient client) : _client = client;

  final SupabaseClient _client;
  late final SyncApi unchecked = ServerSyncApi(_client);

  @override
  Future<PushResponse> push(PushRequest request) async {
    expectContract('push_request', request.toJson());
    final response = await unchecked.push(request);
    expectContract('push_response', response.toJson());
    expect(response.results.map((r) => r.opId), request.ops.map((o) => o.opId));
    return response;
  }

  @override
  Future<PullResponse> pull(PullRequest request) async {
    try {
      return PullResponse.fromJson(await pullJson(request));
    } on FunctionException {
      // Throws what the app gets.
      return unchecked.pull(request);
    }
  }

  /// The answer as the server wrote it.
  Future<Map<String, dynamic>> pullJson(PullRequest request) async {
    expectContract('pull_request', request.toJson());
    final response = await _client.functions.invoke(
      'sync_pull',
      body: request.toJson(),
    );
    final json = response.data as Map<String, dynamic>;
    expectContract('pull_response', json);
    return json;
  }
}

final _contract = jsonDecode(
  File('../contracts/sync.schema.json').readAsStringSync(),
) as Map<String, dynamic>;

List<String> contractErrors(String def, Object? message) => JsonSchema.create({
  r'$schema': _contract[r'$schema'],
  r'$defs': _contract[r'$defs'],
  r'$ref': '#/\$defs/$def',
}).validate(message).errors.map((e) => '$e').toList();

void expectContract(String def, Object? message) =>
    expect(contractErrors(def, message), isEmpty, reason: def);
