import 'dart:io';

import 'package:app/data/local/local_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// The best of several runs, so that a busy CI machine does not fail the test.
Future<Duration> _best(int runs, Future<void> Function() body) async {
  var best = const Duration(days: 1);
  for (var i = 0; i < runs; i++) {
    final watch = Stopwatch()..start();
    await body();
    if (watch.elapsed < best) best = watch.elapsed;
  }
  return best;
}

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  test('1000 animals', () async {
    late AppDatabase db;
    late LocalFarm farm;
    final dbs = <AppDatabase>[];
    addTearDown(() => Future.wait(dbs.map((db) => db.close())));

    Future<void> addHerd() async {
      dbs.add(db = AppDatabase(NativeDatabase.memory()));
      farm = await LocalFarm.open(db, farmName: 'Ферма');
      for (var from = 0; from < 1000; from += AnimalRepository.maxBatch) {
        await farm.animals.addBatch([
          for (var i = from; i < 1000 && i < from + 300; i++)
            AnimalDraft(tag: '$i', species: Species.cattle, sex: Sex.female),
        ]);
      }
    }

    final insert = await _best(3, addHerd);

    // Weighed every month for a year, with a drawing each.
    await db.batch((batch) async {
      final herd = await db.select(db.animals).get();
      for (final animal in herd) {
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
    late List<HerdEntry> herd;
    final watchHerd = await _best(
      10,
      () async => herd = await farm.animals.watchHerd().first,
    );
    expect(herd, hasLength(1000));
    expect(herd.every((e) => e.lastWeighing?.kg == 312), isTrue);

    stdout.writeln(
      'insert: ${insert.inMilliseconds} ms, '
      'watchHerd: ${watchHerd.inMilliseconds} ms',
    );
    expect(insert, lessThan(const Duration(seconds: 1)));
    expect(watchHerd, lessThan(const Duration(milliseconds: 50)));
  });
}
