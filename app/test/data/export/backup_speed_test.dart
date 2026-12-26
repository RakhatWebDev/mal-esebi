import 'dart:io';

import 'package:app/data/export/farm_backup.dart';
import 'package:app/data/local/local_farm.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../ui/sample_farm.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  Future<AppDatabase> newPhone() async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await LocalFarm.open(db, farmName: 'Ферма');
    return db;
  }

  test('1000 animals weighed every month for a year', () async {
    final db = await newPhone();
    final farm = await LocalFarm.open(db, farmName: 'Ферма');
    for (var from = 0; from < 1000; from += 250) {
      await farm.animals.addBatch([
        for (var i = from; i < from + 250; i++) sampleDraft('$i'),
      ]);
    }
    await db.batch((batch) async {
      for (final animal in await db.select(db.animals).get()) {
        batch.update(
          db.animals,
          AnimalsCompanion(avatar: Value('x' * 20000)),
          where: (a) => a.id.equals(animal.id),
        );
        for (var month = 1; month <= 12; month++) {
          batch.insert(
            db.weighings,
            WeighingsCompanion.insert(
              id: newId(),
              farmId: animal.farmId,
              animalId: animal.id,
              date: CalendarDate(2026, month, 1),
              kg: 300.0 + month,
              source: WeighingSource.scale,
              createdAt: DateTime.utc(2026, month),
            ),
          );
        }
      }
    });

    final watch = Stopwatch()..start();
    final file = await FarmBackup(db).make();
    final made = watch.elapsedMilliseconds;

    final phone = await newPhone();
    final backup = FarmBackup(phone);
    watch.reset();
    final copy = backup.read(file);
    final read = watch.elapsedMilliseconds;
    await backup.restore(copy);
    final restored = watch.elapsedMilliseconds - read;

    stdout.writeln(
      '${file.length ~/ 1000} KB, make: $made ms, read: $read ms, '
      'restore: $restored ms',
    );
    expect(copy.heads, 1000);
    expect(
      (await phone.select(phone.weighings).get()).length,
      12000,
    );
    expect(made + read + restored, lessThan(10000));
  });
}
