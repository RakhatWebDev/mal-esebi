import 'dart:io';

import 'package:app/data/local/local_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() => dir = Directory.systemTemp.createTempSync('mal_esebi'));
  tearDown(() => dir.deleteSync(recursive: true));

  List<AnimalDraft> cows(int from, int count) => [
    for (var i = from; i < from + count; i++)
      AnimalDraft(tag: '$i', species: Species.cattle, sex: Sex.female),
  ];

  Future<void> expectConsistent(AppDatabase db, int animals) async {
    final check = await db.customSelect('PRAGMA integrity_check').getSingle();
    expect(check.data.values.single, 'ok');
    final rows = await db.select(db.animals).get();
    final ops = await db.select(db.ops).get();
    expect(rows, hasLength(animals));
    expect(ops.map((o) => o.entityId).toSet(), rows.map((a) => a.id).toSet());
  }

  test('data is there after the app is started again', () async {
    final file = File('${dir.path}/db.sqlite');
    var db = AppDatabase(NativeDatabase(file));
    var farm = await LocalFarm.open(db, farmName: 'Ферма');
    final id = await farm.animals.add(
      cows(1, 1).single,
      firstWeighing: WeighingDraft(date: CalendarDate(2026, 12, 25), kg: 400),
    );
    final before = await farm.farm.watch().first;
    await db.close();

    db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    farm = await LocalFarm.open(db, farmName: 'Ферма');
    expect(await farm.farm.watch().first, before);
    final entry = (await farm.animals.watchHerd().first).single;
    expect((entry.id, entry.lastWeighing?.kg), (id, 400));
    expect(await db.select(db.ops).get(), hasLength(2));
  });

  test('an app killed before the end of a save loses only that save', () async {
    final file = File('${dir.path}/db.sqlite');
    final killed = File('${dir.path}/killed.sqlite');
    final spy = _BeforeCommit();
    final db = AppDatabase(
      // The small cache makes SQLite write to the file before the commit.
      NativeDatabase(
        file,
        setup: (raw) => raw.execute('PRAGMA cache_size = 5'),
      ).interceptWith(spy),
    );
    addTearDown(db.close);
    final farm = await LocalFarm.open(db, farmName: 'Ферма');
    await farm.animals.addBatch(cows(0, 100));
    final saved = file.lengthSync();

    // What the disk holds at this moment is what a killed app leaves behind.
    spy.action = () {
      file.copySync(killed.path);
      File('${file.path}-journal').copySync('${killed.path}-journal');
    };
    await farm.animals.addBatch(cows(100, 300));
    spy.action = null;
    expect(killed.lengthSync(), greaterThan(saved), reason: 'half-written');

    final restarted = AppDatabase(NativeDatabase(killed));
    addTearDown(restarted.close);
    await expectConsistent(restarted, 100);
    final again = await LocalFarm.open(restarted, farmName: 'Ферма');
    expect((await again.animals.addBatch(cows(100, 300))).added, 300);
    await expectConsistent(restarted, 400);
  });

  test('nothing is saved when the operation cannot be queued', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final farm = await LocalFarm.open(db, farmName: 'Ферма');
    final id = await farm.animals.add(cows(1, 1).single);
    final animal = (await farm.animals.watchAnimal(id).first)!;
    final hay = await farm.hay.watch().first;
    final settings = await farm.farm.watch().first;
    final weighing = WeighingDraft(date: CalendarDate(2026, 12, 25), kg: 400);
    final weighingId = await farm.weighings.add(id, weighing);
    await db.customStatement(
      'CREATE TRIGGER full BEFORE INSERT ON ops '
      "BEGIN SELECT RAISE(ABORT, 'disk is full'); END",
    );

    final changes = <String, Future<void> Function()>{
      'add': () => farm.animals.add(cows(2, 1).single),
      'addBatch': () => farm.animals.addBatch(cows(2, 5)),
      'edit': () => farm.animals.edit(
        from: animal,
        to: animal.copyWith(notes: 'x'),
      ),
      'delete': () => farm.animals.delete(id),
      'weigh': () => farm.weighings.add(id, weighing),
      'delete a weighing': () => farm.weighings.delete(weighingId),
      'hay': () => farm.hay.setStock(5),
      'rename': () => farm.farm.rename('x'),
    };
    for (final MapEntry(key: name, value: change) in changes.entries) {
      await expectLater(change(), throwsA(anything), reason: name);
    }
    expect(await db.select(db.animals).get(), [animal]);
    expect(await farm.weighings.watchHistory(id).first, hasLength(1));
    expect(await farm.hay.watch().first, hay);
    expect(await farm.farm.watch().first, settings);
  });
}

class _BeforeCommit extends QueryInterceptor {
  void Function()? action;

  @override
  Future<void> commitTransaction(TransactionExecutor inner) {
    action?.call();
    return super.commitTransaction(inner);
  }
}
