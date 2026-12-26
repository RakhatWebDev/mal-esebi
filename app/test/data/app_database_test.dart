import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  final now = DateTime.utc(2026, 12, 25, 3, 10, 0, 123);
  final farmId = newId();

  WeighingsCompanion weighing(double kg, {WeighingSource? source}) =>
      WeighingsCompanion.insert(
        id: newId(),
        farmId: farmId,
        animalId: newId(),
        date: CalendarDate(2026, 12, 25),
        kg: kg,
        source: source ?? WeighingSource.scale,
        createdAt: now,
      );

  test('an animal comes back as it was saved', () async {
    final animal = Animal(
      id: newId(),
      farmId: farmId,
      tag: '0412',
      species: Species.cattle,
      sex: Sex.female,
      birthDate: CalendarDate(2021, 10, 25),
      birthApprox: true,
      notes: 'Хромает',
      fieldTs: {'tag': now},
      updatedAt: now,
    );
    await db
        .into(db.animals)
        .insert(
          AnimalsCompanion.insert(
            id: animal.id,
            farmId: animal.farmId,
            tag: animal.tag,
            tagTemp: animal.tagTemp,
            oldTags: animal.oldTags,
            species: animal.species,
            sex: animal.sex,
            birthDate: Value(animal.birthDate),
            birthApprox: animal.birthApprox,
            notes: Value(animal.notes),
            isExample: animal.isExample,
            tagConflict: animal.tagConflict,
            fieldTs: animal.fieldTs,
            updatedAt: animal.updatedAt,
          ),
        );
    expect(await db.select(db.animals).getSingle(), animal);

    final raw = await db.customSelect('select * from animals').getSingle();
    expect(raw.data, containsPair('sex', 'f'));
    expect(raw.data, containsPair('birth_date', '2021-10-25'));
  });

  test('a weighing with measurements comes back as it was saved', () async {
    const measurements = Measurements(
      bodyLengthCm: 151.5,
      distanceM: 2.8,
      angleDeg: 6.5,
      depthValidRatio: 0.91,
      framesUsed: 3,
      quality: 0.87,
    );
    await db
        .into(db.weighings)
        .insert(
          weighing(410, source: WeighingSource.photo).copyWith(
            kgLow: const Value(370),
            kgHigh: const Value(450),
            measurements: const Value(measurements),
          ),
        );
    final saved = await db.select(db.weighings).getSingle();
    expect(saved.measurements, measurements);
    expect(saved.date, CalendarDate(2026, 12, 25));
    expect(saved.createdAt, now);
  });

  test('operations keep the order in which they were made', () async {
    for (final note in ['a', 'b']) {
      await db
          .into(db.ops)
          .insert(
            OpsCompanion.insert(
              opId: newId(),
              entity: OpEntity.hayConfig,
              entityId: farmId,
              patch: {'note': note},
              clientTs: now,
              deviceId: newId(),
              status: OpStatus.pending,
            ),
          );
    }
    final ops = await (db.select(
      db.ops,
    )..orderBy([(o) => OrderingTerm.asc(o.seq)])).get();
    expect(ops.map((o) => o.patch['note']), ['a', 'b']);
    expect(ops.first.status, OpStatus.pending);
    expect(ops.first.clientTs, now);
  });

  group('refuses what the server would refuse', () {
    Matcher fails() => throwsA(
      isA<SqliteException>().having(
        (e) => e.message,
        'message',
        contains('CHECK constraint'),
      ),
    );

    for (final kg in [0.0, -5.0, 1500.0]) {
      test('$kg kg', () async {
        await expectLater(db.into(db.weighings).insert(weighing(kg)), fails());
      });
    }

    test('a weight from a photo without a range', () async {
      final row = weighing(410, source: WeighingSource.photo);
      await expectLater(db.into(db.weighings).insert(row), fails());
    });

    test('a range that misses the weight', () async {
      final row = weighing(
        400,
        source: WeighingSource.photo,
      ).copyWith(kgLow: const Value(410), kgHigh: const Value(450));
      await expectLater(db.into(db.weighings).insert(row), fails());
    });

    for (final tag in ['', ' 1', '1 ', 'x' * 41]) {
      test('the tag "$tag"', () async {
        final row = AnimalsCompanion.insert(
          id: newId(),
          farmId: farmId,
          tag: tag,
          tagTemp: false,
          oldTags: const [],
          species: Species.sheep,
          sex: Sex.male,
          birthApprox: false,
          isExample: false,
          tagConflict: false,
          fieldTs: const {},
          updatedAt: now,
        );
        await expectLater(db.into(db.animals).insert(row), fails());
      });
    }
  });
}
