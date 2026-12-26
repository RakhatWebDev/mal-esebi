import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/models.dart';
import '../schema/app_database.dart';

typedef _Row = Map<String, dynamic>;

/// Rows by the name of their table.
typedef _Tables = Map<String, List<_Row>>;

/// Brings the rows of version N of the database to version N + 1, the same way
/// as the migration in [AppDatabase] does on a phone.
const _upgrades = <int, void Function(_Tables tables)>{
  1: _toVersion2,
  2: _toVersion3,
};

void _toVersion2(_Tables tables) {
  for (final animal in tables['animals']!) {
    animal
      ..remove('sale_date')
      ..addAll({'tag_temp': 0, 'old_tags': '[]'});
  }
  for (final hay in tables['hay_config']!) {
    hay['frost_percent'] = 0;
  }
}

void _toVersion3(_Tables tables) {
  for (final hay in tables['hay_config']!) {
    hay
      ..remove('feeding_from')
      ..remove('frost_percent')
      ..addAll({'winters': '{}', 'frost': '{}'});
  }
}

final farmBackupProvider = Provider<FarmBackup>(
  (ref) => throw StateError('Override the provider in ProviderScope'),
);

/// Copies the farm of this phone to a file and back.
///
/// The file is JSON with the rows as SQLite has them, so new tables and columns
/// get into it by themselves. Photos are not in it. Neither is what ties the
/// phone to the server, see [_ofThisPhone]: the file is sent in messengers, and
/// anyone who has the join code can change the farm.
class FarmBackup {
  FarmBackup(this._db, {this._now = DateTime.now});

  final AppDatabase _db;
  final DateTime Function() _now;

  static const _format = 'mal-esebi';

  late final _ofThisPhone = {_db.syncStates, _db.farmMembers};
  late final _copied = [
    for (final table in _db.allTables)
      if (!_ofThisPhone.contains(table)) table,
  ];

  Future<Uint8List> make() async {
    final tables = await _db.transaction(
      () async => {
        for (final table in _copied)
          table.actualTableName: [
            for (final row
                in await _db
                    .customSelect('SELECT * FROM ${table.actualTableName}')
                    .get())
              {
                ...row.data,
                if (table == _db.farms) 'join_code': null,
                if (table == _db.photos) 'local_path': null,
              },
          ],
      },
    );
    return utf8.encode(
      jsonEncode({
        'format': _format,
        'version': _db.schemaVersion,
        'created_at': _now().toUtc().toIso8601String(),
        'tables': tables,
      }),
    );
  }

  /// Checks [file] and changes nothing.
  ///
  /// Throws [DamagedBackupException] or [NewerBackupException].
  BackupFile read(Uint8List file) {
    try {
      final json = jsonDecode(utf8.decode(file)) as Map<String, dynamic>;
      if (json['format'] != _format) throw const FormatException('format');
      final version = json['version'] as int;
      if (version > _db.schemaVersion) throw const NewerBackupException();
      final tables = {
        for (final MapEntry(key: name, value: rows)
            in (json['tables'] as Map<String, dynamic>).entries)
          name: (rows as List<dynamic>).cast<_Row>(),
      };
      for (var from = version; from < _db.schemaVersion; from++) {
        _upgrades[from]!(tables);
      }
      _check(tables);
      return BackupFile._(
        createdAt: DateTime.parse(json['created_at'] as String).toUtc(),
        tables: tables,
        heads: tables[_db.animals.actualTableName]!
            .where((a) => a['deleted_at'] == null && a['left_date'] == null)
            .length,
      );
    } on NewerBackupException {
      rethrow;
    } on Object catch (error) {
      // Any other shape of the file ends in a failed cast or conversion.
      throw DamagedBackupException(error);
    }
  }

  /// Throws when the app could not work with [tables].
  void _check(_Tables tables) {
    for (final table in _copied) {
      for (final row in tables[table.actualTableName]!) {
        for (final MapEntry(key: column, :value) in row.entries) {
          if (!table.columnsByName.containsKey(column) ||
              value is Map ||
              value is List) {
            throw FormatException('${table.actualTableName}.$column', value);
          }
        }
        table.map(row);
      }
    }
    // A phone has one farm.
    tables[_db.farms.actualTableName]!.single;
    tables[_db.hayConfigs.actualTableName]!.single;
  }

  /// Puts [file] in the place of everything on this phone, or changes nothing.
  ///
  /// Throws [FarmOnServerException] on a phone whose farm is on the server: it
  /// gets the data from there.
  Future<void> restore(BackupFile file) => _db.transaction(() async {
    final phone = await _db.select(_db.syncStates).getSingle();
    if (phone.userId != null) throw const FarmOnServerException();
    final photoFiles = {
      for (final photo in await _db.select(_db.photos).get())
        photo.id: photo.localPath,
    };

    for (final table in _db.allTables) {
      await _db.delete(table).go();
    }
    await _db.batch((batch) {
      for (final table in _copied) {
        for (final row in file._tables[table.actualTableName]!) {
          batch.customStatement(
            'INSERT INTO ${table.actualTableName} (${row.keys.join(', ')}) '
            'VALUES (${row.keys.map((_) => '?').join(', ')})',
            row.values.toList(),
            [TableUpdate.onTable(table)],
          );
        }
      }
    });
    for (final photo in await _db.select(_db.photos).get()) {
      await (_db.update(_db.photos)..where((p) => p.id.equals(photo.id))).write(
        PhotosCompanion(localPath: Value(photoFiles[photo.id])),
      );
    }

    final farm = await _db.select(_db.farms).getSingle();
    // Another phone may go on with the same farm, so this one gets its own id.
    await _db
        .into(_db.syncStates)
        .insert(SyncStatesCompanion.insert(deviceId: newId(), farmId: farm.id));
  });
}

/// A copy that was read and checked by [FarmBackup.read].
class BackupFile {
  BackupFile._({
    required this.createdAt,
    required this._tables,
    required this.heads,
  });

  final DateTime createdAt;
  final _Tables _tables;

  /// How many animals the herd list will show.
  final int heads;
}

/// Not a copy of the farm, or a spoiled one.
class DamagedBackupException implements Exception {
  const DamagedBackupException(this.reason);

  final Object reason;

  @override
  String toString() => 'Not a copy of a farm: $reason';
}

/// Made by a newer version of the app.
class NewerBackupException implements Exception {
  const NewerBackupException();
}

class FarmOnServerException implements Exception {
  const FarmOnServerException();
}
