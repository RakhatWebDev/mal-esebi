import 'dart:convert';
import 'dart:io';

import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:drift/drift.dart' show Table, TableInfo;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';

final _root = _json('../contracts/sync.schema.json');
final _defs = _root[r'$defs'] as Map<String, dynamic>;

Map<String, dynamic> _json(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

Map<String, dynamic> _fixture(String name) =>
    _json('../contracts/fixtures/$name.json');

List<String> _errors(String def, Object? message) => JsonSchema.create({
  r'$schema': _root[r'$schema'],
  r'$defs': _defs,
  r'$ref': '#/\$defs/$def',
}).validate(message).errors.map((e) => '$e').toList();

Set<String> _fields(String def) =>
    ((_defs[def] as Map<String, dynamic>)['properties'] as Map<String, dynamic>)
        .keys
        .toSet();

Map<String, dynamic> _op(String entity, Map<String, dynamic> patch) => {
  'op_id': newId(),
  'entity': entity,
  'entity_id': newId(),
  'patch': patch,
  'client_ts': '2026-12-25T03:10:00.000Z',
  'device_id': newId(),
};

void main() {
  group('example messages match the schema and survive the models', () {
    final models =
        <String, Map<String, dynamic> Function(Map<String, dynamic>)>{
          'push_request': (json) => PushRequest.fromJson(json).toJson(),
          'push_response': (json) => PushResponse.fromJson(json).toJson(),
          'pull_request': (json) => PullRequest.fromJson(json).toJson(),
          'pull_response': (json) => PullResponse.fromJson(json).toJson(),
        };
    for (final MapEntry(key: name, value: roundTrip) in models.entries) {
      test(name, () {
        final message = _fixture(name);
        expect(_errors(name, message), isEmpty);
        final written = jsonDecode(jsonEncode(roundTrip(message)));
        expect(written, message);
        expect(_errors(name, written), isEmpty);
      });
    }
  });

  test('every def is a valid schema', () {
    for (final def in _defs.keys) {
      expect(() => _errors(def, null), returnsNormally, reason: def);
    }
  });

  group('patches', () {
    final weighing = {
      'animal_id': newId(),
      'date': '2026-12-25',
      'kg': 412.5,
      'source': 'scale',
      'created_at': '2026-12-25T03:10:00.000Z',
    };
    final photoWeight = {
      ...weighing,
      'source': 'photo',
      'kg_low': 370,
      'kg_high': 455,
      'model_version': 'v1',
    };
    final left = {
      'left_date': '2026-12-25',
      'left_reason': 'sold',
      'sale_price': 450000,
    };
    final accepted = {
      'one field': _op('animals', {'notes': null}),
      'a weight from scales': _op('weighings', weighing),
      'a weight from a photo': _op('weighings', photoWeight),
      'one hay norm': _op('hay_config', {
        'norms': {'cow': 11},
      }),
      'a hay norm from a day': _op('hay_config', {
        'norms': {'cow@2026-12-25': 11},
      }),
      'frost from one day to another': _op('hay_config', {
        'frost': {'2026-12-25': 20, '2027-01-10': 0},
      }),
      'a removed winter and a new one': _op('hay_config', {
        'winters': {'2026-11-01': 0, '2026-11-15': 180},
      }),
      'an official tag instead of a temporary number': _op('animals', {
        'tag': '0517',
        'tag_temp': false,
        'inzh': 'KZL112345678',
        'registered_date': '2026-12-25',
      }),
      'an animal that left': _op('animals', left),
      'an animal that is back': _op('animals', {
        'left_date': null,
        'left_reason': null,
        'sale_price': null,
      }),
    };
    accepted.forEach((what, op) {
      test('accepts $what', () => expect(_errors('op', op), isEmpty));
    });

    final refused = {
      'an empty patch': _op('animals', {}),
      'an unknown field': _op('animals', {'color': 'red'}),
      'a field set by the server': _op('animals', {'tag_conflict': false}),
      'a tag with spaces around it': _op('animals', {'tag': ' 12'}),
      'a day in another format': _op('animals', {'birth_date': '25.12.2026'}),
      'time without a zone': {
        ..._op('animals', {'notes': 'x'}),
        'client_ts': '2026-12-25T03:10:00.000',
      },
      'an edited weighing': _op('weighings', {'kg': 400}),
      '0 kg': _op('weighings', {...weighing, 'kg': 0}),
      '1500 kg': _op('weighings', {...weighing, 'kg': 1500}),
      'a weight from a photo without a range': _op(
        'weighings',
        {...photoWeight}..remove('kg_low'),
      ),
      'a negative norm': _op('hay_config', {
        'norms': {'cow@2026-12-25': -1},
      }),
      'a norm of an unknown group': _op('hay_config', {
        'norms': {'goat@2026-12-25': 1},
      }),
      'a norm from a day in another format': _op('hay_config', {
        'norms': {'cow@25.12.2026': 1},
      }),
      'an empty old tag': _op('animals', {
        'old_tags': ['0412', ''],
      }),
      'a day of leaving without a reason': _op(
        'animals',
        {...left}..remove('left_reason'),
      ),
      'a reason of leaving without a day': _op(
        'animals',
        {...left}..remove('left_date'),
      ),
      'a reason without a day': _op('animals', {...left, 'left_date': null}),
      'a day without a reason': _op('animals', {...left, 'left_reason': null}),
      'an unknown reason': _op('animals', {...left, 'left_reason': 'gift'}),
      'a negative price': _op('animals', {...left, 'sale_price': -1}),
      'a bale of 0 kg': _op('hay_config', {'bale_kg': 0}),
      '101 % for frost': _op('hay_config', {
        'frost': {'2026-12-25': 101},
      }),
      'frost without a day': _op('hay_config', {'frost': 20}),
      'a winter of 367 days': _op('hay_config', {
        'winters': {'2026-11-01': 367},
      }),
      'a winter from a day in another format': _op('hay_config', {
        'winters': {'01.11.2026': 180},
      }),
      'no winters at all': _op('hay_config', {'winters': <String, int>{}}),
    };
    refused.forEach((what, op) {
      test('refuses $what', () => expect(_errors('op', op), isNotEmpty));
    });
  });

  test('instants are written in UTC', () {
    final local = DateTime(2026, 12, 25, 8, 10);
    final op = Op(
      opId: newId(),
      entity: OpEntity.animals,
      entityId: newId(),
      patch: const {'notes': 'x'},
      clientTs: local,
      deviceId: newId(),
    );
    expect(op.toJson()['client_ts'], local.toUtc().toIso8601String());
    expect(op.toJson()['client_ts'], endsWith('Z'));
  });

  group('the same fields everywhere', () {
    final db = AppDatabase(NativeDatabase.memory());
    tearDownAll(db.close);

    // Columns that exist only on the phone.
    const onlyOnPhone = {
      'photos': {'local_path'},
    };
    // Lists that backend/supabase/tests checks against the real database.
    final server = {
      for (final m
          in RegExp(r"columns_are\('public', '(\w+)', array\[([^\]]+)\]")
              .allMatches(
                File('../backend/supabase/tests/0001_schema_test.sql')
                    .readAsStringSync(),
              ))
        m[1]!: RegExp(r"'(\w+)'").allMatches(m[2]!).map((c) => c[1]!).toSet(),
    };
    final tables = <String, TableInfo<Table, Object?>>{
      'farm': db.farms,
      'farm_member': db.farmMembers,
      'animal': db.animals,
      'weighing': db.weighings,
      'photo': db.photos,
      'hay_config': db.hayConfigs,
    };
    tables.forEach((def, table) {
      final name = table.actualTableName;
      test(name, () {
        final phone = table.$columns.map((c) => c.name).toSet();
        expect(phone.difference(onlyOnPhone[name] ?? {}), _fields(def));
        expect(server[name]!.difference({'server_seq'}), _fields(def));
      });
    });

    test('hay norms and groups', () {
      expect(const HayNorms().toJson().keys, [
        for (final group in AnimalGroup.values) group.code,
      ]);
      for (final group in AnimalGroup.values) {
        for (final key in [group.code, '${group.code}@2026-12-25']) {
          final op = _op('hay_config', {
            'norms': {key: 1},
          });
          expect(_errors('op', op), isEmpty, reason: key);
        }
      }
    });
  });
}
