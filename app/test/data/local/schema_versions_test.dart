import 'dart:io';

import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// `test/data/schemas/v<N>.sql` is the database that version N of the schema
/// makes on a phone. Never change the file of a released version: raise
/// `schemaVersion`, write the migration and add a file for the new version.
/// Without its file the test fails and prints what to put there.
File _file(int version) => File('test/data/schemas/v$version.sql');

/// The database of a phone that has version [from] with these [rows], or a new
/// one.
AppDatabase _phone({int? from, String rows = ''}) => AppDatabase(
  NativeDatabase.memory(
    setup: (raw) {
      if (from == null) return;
      raw
        ..execute(_file(from).readAsStringSync())
        ..execute(rows)
        ..userVersion = from;
    },
  ),
);

/// The schema and its version after the app has opened the database.
Future<(String, int)> _open({int? from}) => _schemaOf(_phone(from: from));

Future<(String, int)> _schemaOf(AppDatabase db) async {
  final rows = await db
      .customSelect(
        'SELECT sql FROM sqlite_master WHERE sql IS NOT NULL '
        "AND name NOT LIKE 'sqlite_%' ORDER BY name",
      )
      .get();
  await db.close();
  final schema = [for (final row in rows) '${row.data['sql']};\n'].join();
  return (schema, db.schemaVersion);
}

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('a new phone gets the recorded schema', () async {
    final (schema, version) = await _open();
    final file = _file(version);
    expect(
      schema,
      file.existsSync() ? file.readAsStringSync() : 'the content of $file',
    );
  });

  test('a phone with any earlier version gets the same schema', () async {
    final (schema, latest) = await _open();
    for (var version = 1; version <= latest; version++) {
      final (upgraded, _) = await _open(from: version);
      expect(upgraded, schema, reason: 'from version $version');
    }
  });

  for (final from in [null, 1, 2]) {
    final phone = from == null ? 'a new phone' : 'a phone with version $from';
    test('$phone opens after a start that was cut off', () async {
      final (schema, _) = await _open();
      final folder = Directory.systemTemp.createTempSync('cut_off');
      addTearDown(() => folder.deleteSync(recursive: true));

      var started = false;
      for (var saved = 0; !started; saved++) {
        // The person closes the app when it has saved so many changes.
        var left = saved;
        final file = File('${folder.path}/$saved.db');
        final cutOff = AppDatabase(
          NativeDatabase(
            file,
            setup: (raw) {
              if (from != null) {
                raw
                  ..execute(_file(from).readAsStringSync())
                  ..userVersion = from;
              }
              raw.commitFilter = () => left-- > 0;
            },
          ),
        );
        started = await cutOff
            .customSelect('SELECT 1')
            .get()
            .then((_) => true, onError: (_) => false);
        await cutOff.close().catchError((_) {});

        final (again, _) = await _schemaOf(AppDatabase(NativeDatabase(file)));
        expect(again, schema, reason: 'closed after $saved changes');
      }
    });
  }

  test('an old app does not touch the database of a newer one', () async {
    late int Function() version;
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          raw.userVersion = 1000;
          version = () => raw.userVersion;
        },
      ),
    );
    await expectLater(db.select(db.animals).get(), throwsStateError);
    expect(db.savedByNewerApp, isTrue);
    expect(version(), 1000);
    await db.close().catchError((_) {});
  });

  test('what was saved in version 1 stays', () async {
    final db = _phone(
      from: 1,
      rows: '''
INSERT INTO animals (id, farm_id, tag, species, sex, birth_date, birth_approx, mother_tag, inzh, notes, is_example, tag_conflict, field_ts, updated_at)
  VALUES ('a1', 'f1', '0412', 'cattle', 'f', '2021-10-25', 1, '0007', 'KZL110000412', 'x', 0, 1, '{"tag":"2026-12-25T03:10:00.000Z"}', '2026-12-25T03:14:02.500Z');
INSERT INTO weighings (id, farm_id, animal_id, date, kg, source, created_at)
  VALUES ('w1', 'f1', 'a1', '2026-12-25', 412.5, 'scale', '2026-12-25T03:10:00.000Z');
INSERT INTO hay_config (farm_id, days_on_hay, stock_t, norms, field_ts)
  VALUES ('f1', 200, 900.5, '{"cow":11,"bull":16,"heifer":7,"steer":6,"calf":3,"sheep":1.8}', '{}');
INSERT INTO ops (op_id, entity, entity_id, patch, client_ts, device_id, status)
  VALUES ('o1', 'animals', 'a1', '{"notes":"x"}', '2026-12-25T03:14:00.000Z', 'd1', 'pending');
INSERT INTO sync_state (id, device_id, farm_id, user_id, server_seq)
  VALUES (1, 'd1', 'f1', 'u1', 57);
''',
    );
    addTearDown(db.close);
    expect(
      await db.select(db.animals).getSingle(),
      Animal(
        id: 'a1',
        farmId: 'f1',
        tag: '0412',
        species: Species.cattle,
        sex: Sex.female,
        birthDate: CalendarDate(2021, 10, 25),
        birthApprox: true,
        motherTag: '0007',
        inzh: 'KZL110000412',
        notes: 'x',
        tagConflict: true,
        fieldTs: {'tag': DateTime.utc(2026, 12, 25, 3, 10)},
        updatedAt: DateTime.utc(2026, 12, 25, 3, 14, 2, 500),
      ),
    );
    expect((await db.select(db.weighings).getSingle()).kg, 412.5);
    expect(
      await db.select(db.hayConfigs).getSingle(),
      const HayConfig(
        farmId: 'f1',
        daysOnHay: 200,
        stockT: 900.5,
        norms: HayNorms(cow: 11, sheep: 1.8),
      ),
    );
    expect((await db.select(db.ops).getSingle()).patch, {'notes': 'x'});
    final sync = await db.select(db.syncStates).getSingle();
    expect((sync.deviceId, sync.farmId, sync.userId), ('d1', 'f1', 'u1'));
  });

  test('what was saved in version 2 stays', () async {
    final db = _phone(
      from: 2,
      rows: '''
INSERT INTO animals (id, farm_id, tag, tag_temp, old_tags, species, sex, birth_approx, left_date, left_reason, sale_price, is_example, tag_conflict, field_ts, updated_at)
  VALUES ('a1', 'f1', '0412/1', 1, '["0411"]', 'cattle', 'm', 0, '2026-12-25', 'sold', 450000, 0, 0, '{}', '2026-12-25T03:14:02.500Z');
INSERT INTO hay_config (farm_id, days_on_hay, stock_t, stock_date, bale_kg, frost_percent, norms, field_ts)
  VALUES ('f1', 200, 75.25, '2026-12-25', 250, 0, '{"cow":11,"bull":16,"heifer":7,"steer":6,"calf":3,"sheep":1.8}', '{"norms.cow":"2026-12-25T03:10:00.000Z"}');
''',
    );
    addTearDown(db.close);
    expect(
      await db.select(db.animals).getSingle(),
      Animal(
        id: 'a1',
        farmId: 'f1',
        tag: '0412/1',
        tagTemp: true,
        oldTags: ['0411'],
        species: Species.cattle,
        sex: Sex.male,
        leftDate: CalendarDate(2026, 12, 25),
        leftReason: LeftReason.sold,
        salePrice: 450000,
        updatedAt: DateTime.utc(2026, 12, 25, 3, 14, 2, 500),
      ),
    );
    expect(
      await db.select(db.hayConfigs).getSingle(),
      HayConfig(
        farmId: 'f1',
        daysOnHay: 200,
        stockT: 75.25,
        stockDate: CalendarDate(2026, 12, 25),
        baleKg: 250,
        norms: const HayNorms(cow: 11, sheep: 1.8),
        fieldTs: {'norms.cow': DateTime.utc(2026, 12, 25, 3, 10)},
      ),
    );
  });

  for (final version in [1, 2]) {
    test('a phone with version $version asks for every row again', () async {
      final db = _phone(
        from: version,
        rows:
            'INSERT INTO sync_state '
            '(id, device_id, farm_id, user_id, server_seq) '
            "VALUES (1, 'd1', 'f1', 'u1', 57)",
      );
      addTearDown(db.close);
      expect((await db.select(db.syncStates).getSingle()).serverSeq, 0);
    });
  }
}
