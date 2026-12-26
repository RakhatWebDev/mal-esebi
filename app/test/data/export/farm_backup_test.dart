import 'dart:convert';
import 'dart:io';

import 'package:app/data/export/farm_backup.dart';
import 'package:app/data/local/local_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'full_farm.dart';

final _now = DateTime.utc(2026, 12, 26, 4, 30);

AppDatabase _open() {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  return db;
}

/// A phone right after the first start of the app.
Future<AppDatabase> _newPhone() async {
  final db = _open();
  await LocalFarm.open(db, farmName: 'Ферма');
  return db;
}

FarmBackup _backup(AppDatabase db) => FarmBackup(db, now: () => _now);

Future<Uint8List> _copyOfFullFarm({bool connected = false}) async {
  final db = _open();
  await fillFarm(db, connected: connected);
  return _backup(db).make();
}

Map<String, dynamic> _decode(Uint8List copy) =>
    jsonDecode(utf8.decode(copy)) as Map<String, dynamic>;

Uint8List _encode(Object? json) => utf8.encode(jsonEncode(json));

/// `copies/v<N>.json` is the copy that version N of the schema makes. Never
/// change the file of a released version. When the schema changes, tell
/// `farm_backup.dart` how to bring the rows of the previous version to the new
/// one, and add a file for the new version: without it the test fails and
/// prints what to put there.
File _recorded(int version) => File('test/data/export/copies/v$version.json');

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('the sample has a value in every column', () async {
    final db = _open();
    await fillFarm(db, connected: true);
    final rows = await allRows(db);
    for (final table in db.allTables) {
      for (final column in table.$columns) {
        expect(
          rows[table.actualTableName]!.any((row) => row[column.name] != null),
          isTrue,
          reason: 'fill ${table.actualTableName}.${column.name} in fillFarm',
        );
      }
    }
  });

  test('a new phone gets the same herd, weighings, hay, settings and '
      'queue', () async {
    final source = _open();
    await fillFarm(source);
    final backup = await _backup(source).make();

    final phone = await _newPhone();
    final before = await allRows(phone);
    await _backup(phone).restore(_backup(phone).read(backup));

    final expected = await allRows(source);
    final restored = await allRows(phone);
    for (final table in ['animals', 'weighings', 'hay_config', 'ops']) {
      expect(restored[table], expected[table], reason: table);
    }
    expect(restored['farms'], [
      {...expected['farms']!.single, 'join_code': null},
    ]);
    // The files of the photos are not in the copy.
    expect(restored['photos'], [
      {...expected['photos']!.single, 'local_path': null},
    ]);
    expect(restored['farm_members'], isEmpty);
    final deviceId = restored['sync_state']!.single['device_id'];
    expect(deviceId, isNot(expected['sync_state']!.single['device_id']));
    expect(deviceId, isNot(before['sync_state']!.single['device_id']));
    expect(restored['sync_state'], [
      {
        'id': 1,
        'device_id': deviceId,
        'farm_id': farmId,
        'user_id': null,
        'server_seq': 0,
        'last_sync_at': null,
      },
    ]);
  });

  test('the app goes on with the restored herd', () async {
    final db = await _newPhone();
    final farm = await LocalFarm.open(db, farmName: 'Ферма');
    final tags = farm.animals.watchHerd().map(
      (herd) => {for (final animal in herd) animal.tag},
    );
    final seen = expectLater(
      tags,
      emitsInOrder([
        <String>{},
        {'0412', '7'},
        {'0412', '7', '0500'},
      ]),
    );
    await pumpEventQueue();
    final backup = _backup(db);
    await backup.restore(backup.read(await _copyOfFullFarm()));
    await pumpEventQueue();
    await farm.animals.add(
      const AnimalDraft(tag: '0500', species: Species.cattle, sex: Sex.female),
    );
    await seen;

    final phone = await db.select(db.syncStates).getSingle();
    final added = (await db.select(db.ops).get()).last;
    expect((added.seq, added.deviceId), (43, phone.deviceId));
  });

  test('says when it was made and how many animals it has', () async {
    final copy = _backup(_open()).read(await _copyOfFullFarm());
    expect(copy.createdAt, _now);
    expect(copy.heads, 2);
  });

  test('has no secrets of the farm', () async {
    final text = utf8.decode(await _copyOfFullFarm(connected: true));
    expect(text, isNot(contains('ABC234')));
    expect(text, isNot(contains('farm_members')));
    expect(text, isNot(contains('sync_state')));
  });

  test('photos that are on this phone stay', () async {
    final db = _open();
    await fillFarm(db);
    final backup = _backup(db);
    await backup.restore(backup.read(await backup.make()));
    final photo = await db.select(db.photos).getSingle();
    expect(photo.localPath, 'photos/30.jpg');
  });

  test('a phone whose farm is on the server is left as it is', () async {
    final db = _open();
    await fillFarm(db, connected: true);
    final before = await allRows(db);
    final backup = _backup(db);
    await expectLater(
      backup.restore(backup.read(await _copyOfFullFarm())),
      throwsA(isA<FarmOnServerException>()),
    );
    expect(await allRows(db), before);
  });

  group('a file that is not a copy:', () {
    final broken = <String, Future<Uint8List> Function()>{
      'empty': () async => Uint8List(0),
      'a picture': () async => Uint8List.fromList([0x89, 0x50, 0x4e, 0x47]),
      'cut off': () async {
        final copy = await _copyOfFullFarm();
        return copy.sublist(0, copy.length ~/ 2);
      },
      'other JSON': () async => _encode({'animals': <String, dynamic>{}}),
      'a list': () async => _encode([1, 2]),
    };
    for (final MapEntry(key: name, value: make) in broken.entries) {
      test(name, () async {
        final file = await make();
        expect(
          () => _backup(_open()).read(file),
          throwsA(isA<DamagedBackupException>()),
        );
      });
    }
  });

  group('a changed copy:', () {
    Map<String, dynamic> row(Map<String, dynamic> copy, String table) =>
        ((copy['tables'] as Map<String, dynamic>)[table] as List<dynamic>).first
            as Map<String, dynamic>;
    final changes = <String, void Function(Map<String, dynamic> copy)>{
      'no version': (copy) => copy.remove('version'),
      'no date': (copy) => copy.remove('created_at'),
      'a wrong date': (copy) => copy['created_at'] = 'yesterday',
      'no tables': (copy) => copy.remove('tables'),
      'a table is missing': (copy) =>
          (copy['tables'] as Map<String, dynamic>).remove('weighings'),
      'no farm': (copy) =>
          (copy['tables'] as Map<String, dynamic>)['farms'] = <dynamic>[],
      'two farms': (copy) => (copy['tables'] as Map<String, dynamic>).update(
        'farms',
        (farms) => [...farms as List<dynamic>, ...farms],
      ),
      'no hay': (copy) =>
          (copy['tables'] as Map<String, dynamic>)['hay_config'] = <dynamic>[],
      'an unknown species': (copy) => row(copy, 'animals')['species'] = 'goat',
      'no such day': (copy) =>
          row(copy, 'animals')['birth_date'] = '2026-02-30',
      'a column is missing': (copy) => row(copy, 'animals').remove('tag'),
      'an unknown column': (copy) => row(copy, 'animals')['tag") --'] = '1',
      'an object for text': (copy) =>
          row(copy, 'animals')['tag'] = <String, dynamic>{},
      'a row is not an object': (copy) =>
          (copy['tables'] as Map<String, dynamic>)['ops'] = [1],
    };
    for (final MapEntry(key: name, value: change) in changes.entries) {
      test(name, () async {
        final copy = _decode(await _copyOfFullFarm());
        change(copy);
        expect(
          () => _backup(_open()).read(_encode(copy)),
          throwsA(isA<DamagedBackupException>()),
        );
      });
    }

    test('rows that the database refuses change nothing', () async {
      final copy = _decode(await _copyOfFullFarm());
      row(copy, 'weighings')['kg'] = 0;
      final db = _open();
      await fillFarm(db);
      final before = await allRows(db);
      final backup = _backup(db);
      await expectLater(
        backup.restore(backup.read(_encode(copy))),
        throwsA(anything),
      );
      expect(await allRows(db), before);
    });
  });

  test('a copy of a newer app asks for an update', () async {
    final copy = _decode(await _copyOfFullFarm());
    copy['version'] = (copy['version'] as int) + 1;
    copy['tables'] = 'something new';
    expect(
      () => _backup(_open()).read(_encode(copy)),
      throwsA(isA<NewerBackupException>()),
    );
  });

  test('is one moment of a farm that goes on changing', () async {
    for (var wait = 0; wait < 30; wait++) {
      final db = await _newPhone();
      final farm = await LocalFarm.open(db, farmName: 'Ферма');
      final copy = _backup(db).make();
      for (var i = 0; i < wait; i++) {
        await null;
      }
      final added = farm.animals.add(
        const AnimalDraft(
          tag: '0500',
          species: Species.cattle,
          sex: Sex.female,
        ),
      );
      final tables = _decode(await copy)['tables'] as Map<String, dynamic>;
      await added;
      expect(
        (tables['animals'] as List<dynamic>).length,
        (tables['ops'] as List<dynamic>).length,
        reason: 'after $wait steps',
      );
    }
  });

  group('versions:', () {
    test('this version makes the recorded copy', () async {
      final copy = const JsonEncoder.withIndent(' ')
          .convert(_decode(await _copyOfFullFarm(connected: true)));
      final file = _recorded(_open().schemaVersion);
      expect(
        '$copy\n',
        file.existsSync() ? file.readAsStringSync() : 'the content of $file',
      );
    });

    test('a copy of any version gives the rows that a phone with that version '
        'has after the update', () async {
      final latest = _open().schemaVersion;
      for (var version = 1; version <= latest; version++) {
        final file = _recorded(version).readAsBytesSync();
        final tables = _decode(file)['tables'] as Map<String, dynamic>;
        final updated = AppDatabase(
          NativeDatabase.memory(
            setup: (raw) {
              raw.execute(
                File('test/data/schemas/v$version.sql').readAsStringSync(),
              );
              for (final MapEntry(key: table, value: rows) in tables.entries) {
                for (final row
                    in (rows as List<dynamic>).cast<Map<String, dynamic>>()) {
                  raw.execute(
                    'INSERT INTO $table (${row.keys.join(', ')}) '
                    'VALUES (${row.keys.map((_) => '?').join(', ')})',
                    row.values.toList(),
                  );
                }
              }
              raw.userVersion = version;
            },
          ),
        );
        addTearDown(updated.close);
        final expected = await allRows(updated);

        final phone = await _newPhone();
        await _backup(phone).restore(_backup(phone).read(file));
        final restored = await allRows(phone);
        for (final table in tables.keys) {
          expect(
            restored[table],
            expected[table],
            reason: '$table of version $version',
          );
        }
      }
    });
  });
}
