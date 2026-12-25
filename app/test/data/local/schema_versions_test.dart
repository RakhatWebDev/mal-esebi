import 'dart:io';

import 'package:app/data/schema/app_database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// `test/data/schemas/v<N>.sql` is the database that version N of the schema
/// makes on a phone. Never change the file of a released version: raise
/// `schemaVersion`, write the migration and add a file for the new version.
/// Without its file the test fails and prints what to put there.
File _file(int version) => File('test/data/schemas/v$version.sql');

/// Opens the database of a phone that has version [from], or a new one, and
/// returns its schema and version after that.
Future<(String, int)> _open({int? from}) async {
  final db = AppDatabase(
    NativeDatabase.memory(
      setup: (raw) {
        if (from == null) return;
        raw
          ..execute(_file(from).readAsStringSync())
          ..userVersion = from;
      },
    ),
  );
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
}
