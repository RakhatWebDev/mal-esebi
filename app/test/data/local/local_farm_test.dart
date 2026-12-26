import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:app/data/local/local_farm.dart';
import 'package:app/data/providers.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/data/repositories/weighing_repository.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:json_schema/json_schema.dart';

void main() {
  late DateTime now;
  late AppDatabase db;
  late LocalFarm farm;
  setUp(() async {
    now = DateTime.utc(2026, 12, 25, 3);
    db = AppDatabase(NativeDatabase.memory());
    farm = await LocalFarm.open(
      db,
      farmName: 'Ферма',
      now: () => now = now.add(const Duration(seconds: 1)),
    );
  });
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDown(() => db.close());

  Future<List<Op>> ops() =>
      (db.select(db.ops)..orderBy([(o) => OrderingTerm.asc(o.seq)])).get();
  Future<List<Op>> newOps(Future<void> Function() change) async {
    final before = (await ops()).length;
    await change();
    return (await ops()).skip(before).toList();
  }

  AnimalDraft cow(String tag, {bool isExample = false}) => AnimalDraft(
    tag: tag,
    species: Species.cattle,
    sex: Sex.female,
    isExample: isExample,
  );
  WeighingDraft kg(double kg, int day) =>
      WeighingDraft(date: CalendarDate(2026, 12, day), kg: kg);
  Future<Animal> animal(String id) =>
      (db.select(db.animals)..where((a) => a.id.equals(id))).getSingle();

  group('first start', () {
    test('creates the farm once and queues nothing', () async {
      final first = await farm.farm.watch().first;
      final again = await LocalFarm.open(db, farmName: 'Other');
      expect(await again.farm.watch().first, first);
      expect(first.name, 'Ферма');
      expect((await farm.hay.watch().first).farmId, first.id);
      expect(await farm.farm.watchMembers().first, isEmpty);
      expect(await ops(), isEmpty);
    });

    test('screens get the repositories through the providers', () {
      final container = ProviderContainer(overrides: farm.overrides);
      addTearDown(container.dispose);
      expect(container.read(animalRepositoryProvider), farm.animals);
      expect(container.read(weighingRepositoryProvider), farm.weighings);
      expect(container.read(hayRepositoryProvider), farm.hay);
      expect(container.read(farmRepositoryProvider), farm.farm);
    });
  });

  group('herd', () {
    test('shows the latest weighing and follows changes', () async {
      final id = await farm.animals.add(
        cow('0412'),
        firstWeighing: kg(400, 20),
      );
      final weights = StreamIterator(
        farm.animals.watchHerd().map((herd) => herd.single.lastWeighing?.kg),
      );
      Future<double?> next() async {
        await weights.moveNext();
        return weights.current;
      }

      expect(await next(), 400);
      await farm.weighings.add(id, kg(390, 1)); // An older one entered later.
      expect(await next(), 400);
      await farm.weighings.add(id, kg(405, 20)); // The same day, corrected.
      expect(await next(), 405);
      final last = await farm.weighings.add(id, kg(415, 25));
      expect(await next(), 415);
      await farm.weighings.delete(last);
      expect(await next(), 405);
      await weights.cancel();
    });

    test('has everything that lists need, but not the avatar', () async {
      final id = await farm.animals.add(
        AnimalDraft(
          tag: '7',
          species: Species.sheep,
          sex: Sex.male,
          birthDate: CalendarDate(2025, 3, 1),
          birthApprox: true,
          isExample: true,
        ),
      );
      final opened = await animal(id);
      await farm.animals.edit(
        from: opened,
        to: opened.copyWith(avatar: '<svg/>'),
      );
      await farm.animals.add(cow('8'));
      final herd = {
        for (final e in await farm.animals.watchHerd().first) e.tag: e,
      };
      final sheep = herd['7']!;
      expect(
        (sheep.id, sheep.species, sheep.sex, sheep.birthDate),
        (id, Species.sheep, Sex.male, CalendarDate(2025, 3, 1)),
      );
      expect(
        (sheep.birthApprox, sheep.isExample, sheep.hasAvatar),
        (true, true, true),
      );
      expect(sheep.lastWeighing, isNull);
      expect(herd['8']!.hasAvatar, isFalse);
      expect(await farm.animals.avatar(id), '<svg/>');
      expect(await farm.animals.avatar(newId()), isNull);
    });
  });

  group('tags', () {
    test('are trimmed and never repeat', () async {
      final id = await farm.animals.add(cow(' 0412 '));
      expect((await farm.animals.findByTag('0412 '))?.id, id);
      final queued = await newOps(() async {
        await expectLater(
          farm.animals.add(cow('0412'), firstWeighing: kg(400, 1)),
          throwsA(isA<TagTakenException>()),
        );
        await expectLater(
          farm.animals.add(cow('  ')),
          throwsA(isA<EmptyTagException>()),
        );
      });
      expect(queued, isEmpty);
      await farm.animals.delete(id);
      expect(await farm.animals.findByTag('0412'), isNull);
      await farm.animals.add(cow('0412'));
    });

    test('can be edited only to a free one', () async {
      await farm.animals.add(cow('1'));
      final opened = await animal(await farm.animals.add(cow('2')));
      await expectLater(
        farm.animals.edit(
          from: opened,
          to: opened.copyWith(tag: '1'),
        ),
        throwsA(isA<TagTakenException>()),
      );
      await expectLater(
        farm.animals.edit(
          from: opened,
          to: opened.copyWith(tag: ' '),
        ),
        throwsA(isA<EmptyTagException>()),
      );
      expect(await animal(opened.id), opened);
    });

    test('are found when a sync brought the same one twice', () async {
      final first = await animal(await farm.animals.add(cow('1')));
      await db.into(db.animals).insert(_copy(first, id: newId()));
      expect((await farm.animals.findByTag('1'))?.id, first.id);
    });
  });

  group('a batch', () {
    test('skips tags taken in the herd and repeated in the batch', () async {
      await farm.animals.add(cow('0401'));
      late BatchResult result;
      final queued = await newOps(
        () async => result = await farm.animals.addBatch([
          for (final tag in ['0400', '0401', '0402', '0402']) cow(tag),
        ]),
      );
      expect((result.added, result.skipped), (2, 2));
      expect(queued.map((o) => o.patch['tag']), ['0400', '0402']);
      expect(await farm.animals.watchHerd().first, hasLength(3));
    });

    test('with an empty tag adds nothing', () async {
      await expectLater(
        farm.animals.addBatch([cow('1'), cow('')]),
        throwsA(isA<EmptyTagException>()),
      );
      expect(await farm.animals.watchHerd().first, isEmpty);
      expect(await ops(), isEmpty);
    });

    test('can be empty but not above the limit', () async {
      expect((await farm.animals.addBatch(const [])).added, 0);
      await expectLater(
        () => farm.animals.addBatch([
          for (var i = 0; i <= AnimalRepository.maxBatch; i++) cow('$i'),
        ]),
        throwsArgumentError,
      );
    });
  });

  test(
    'what a list adds to the cards is older than what people write',
    () async {
      final about = CalendarDate(2020, 7, 1);
      final ids = [
        await farm.animals.add(cow('0412')),
        await farm.animals.add(
          AnimalDraft(
            tag: '0413',
            species: Species.cattle,
            sex: Sex.female,
            birthDate: about,
            birthApprox: true,
          ),
        ),
        await farm.animals.add(cow('0414')),
      ];
      final created = [
        for (final id in ids) (await animal(id)).fieldTs['tag']!,
      ];
      // Someone corrected this date later.
      final corrected = created[1].add(const Duration(days: 3));
      final second = await animal(ids[1]);
      await (db.update(db.animals)..where((a) => a.id.equals(second.id))).write(
        AnimalsCompanion(
          fieldTs: Value({...second.fieldTs, 'birth_date': corrected}),
        ),
      );
      now = now.add(const Duration(days: 30));

      AnimalDraft found({String? mother, CalendarDate? born}) => AnimalDraft(
        tag: 'x',
        species: Species.cattle,
        sex: Sex.female,
        motherTag: mother,
        birthDate: born,
      );
      final exact = CalendarDate(2020, 4, 1);
      final queued = await newOps(
        () => farm.animals.completeBatch({
          ids[0]: found(mother: '7', born: exact),
          ids[1]: found(mother: '7', born: exact),
          ids[2]: found(),
        }),
      );

      const millisecond = Duration(milliseconds: 1);
      // Together: an older «approximate» must not win over this date.
      const birth = {'birth_date': '2020-04-01', 'birth_approx': false};
      expect(
        [
          for (final op in queued) [op.entityId, op.clientTs, op.patch],
        ],
        [
          [ids[0], created[0].add(millisecond), birth],
          [
            ids[0],
            created[0].add(millisecond),
            {'mother_tag': '7'},
          ],
          [ids[1], corrected.add(millisecond), birth],
          [
            ids[1],
            created[1].add(millisecond),
            {'mother_tag': '7'},
          ],
        ],
      );
      final a = await animal(ids[1]);
      expect((a.birthDate, a.birthApprox, a.motherTag), (exact, false, '7'));
      expect(a.fieldTs['birth_approx'], corrected.add(millisecond));
      expect(a.fieldTs['mother_tag'], created[1].add(millisecond));
      expect(a.updatedAt, now);
    },
  );

  // So a month that a person has set meanwhile on another phone wins.
  test('a calf from a list clears the month at the time it was set', () async {
    final mothers = [
      for (final tag in ['0412', '0413']) await farm.animals.add(cow(tag)),
    ];
    for (final id in mothers) {
      await farm.animals.setDueDate(id, CalendarDate(2027, 4, 1));
    }
    final set = (await animal(mothers[0])).fieldTs['due_date']!;
    now = now.add(const Duration(days: 30));
    AnimalDraft calf(String mother) => AnimalDraft(
      tag: '$mother/1',
      species: Species.cattle,
      sex: Sex.male,
      motherTag: mother,
      birthDate: CalendarDate(2027, 3, 28),
    );
    final queued = await newOps(() async {
      await farm.animals.addBatch([calf('0412')]);
      // This one a person enters now.
      await farm.animals.add(calf('0413'));
    });
    final cleared = {
      for (final op in queued)
        if (op.patch.containsKey('due_date')) op.entityId: op,
    };
    expect(cleared.keys, unorderedEquals(mothers));
    for (final op in cleared.values) {
      expect(op.patch, {'due_date': null});
    }
    final after = set.add(const Duration(milliseconds: 1));
    expect(cleared[mothers[0]]!.clientTs, after);
    expect((await animal(mothers[0])).fieldTs['due_date'], after);
    expect(cleared[mothers[1]]!.clientTs, now);
  });

  group('an edit', () {
    test('keeps and does not resend a change from another phone', () async {
      final id = await farm.animals.add(cow('0412'));
      final opened = await animal(id);
      await (db.update(db.animals)..where((a) => a.id.equals(id))).write(
        const AnimalsCompanion(notes: Value('from another phone')),
      );
      final queued = await newOps(
        () => farm.animals.edit(
          from: opened,
          to: opened.copyWith(tag: ' 0413 ', motherTag: '7'),
        ),
      );
      final saved = await animal(id);
      expect((saved.tag, saved.notes), ('0413', 'from another phone'));
      expect(queued.single.patch, {'tag': '0413', 'mother_tag': '7'});
      expect(saved.fieldTs['tag'], queued.single.clientTs);
      expect(saved.fieldTs['mother_tag'], queued.single.clientTs);
      expect(saved.fieldTs['species'], opened.fieldTs['species']);
    });

    test('sends a date of birth with whether it is approximate', () async {
      final opened = await animal(await farm.animals.add(cow('0412')));
      final queued = await newOps(
        () => farm.animals.edit(
          from: opened,
          to: opened.copyWith(birthDate: CalendarDate(2020, 4, 1)),
        ),
      );
      expect(queued.single.patch, {
        'birth_date': '2020-04-01',
        'birth_approx': false,
      });
    });

    test('can clear a field', () async {
      final opened = await animal(
        await farm.animals.add(
          const AnimalDraft(
            tag: '1',
            species: Species.cattle,
            sex: Sex.male,
            motherTag: '7',
          ),
        ),
      );
      final queued = await newOps(
        () => farm.animals.edit(
          from: opened,
          to: opened.copyWith(motherTag: null),
        ),
      );
      expect((await animal(opened.id)).motherTag, isNull);
      expect(queued.single.patch, {'mother_tag': null});
    });

    test('without changes is not saved', () async {
      final opened = await animal(await farm.animals.add(cow('1')));
      final queued = await newOps(
        () => farm.animals.edit(
          from: opened,
          to: opened.copyWith(tag: '1 '),
        ),
      );
      expect(queued, isEmpty);
    });

    test('cannot touch what only the server sets', () async {
      final opened = await animal(await farm.animals.add(cow('1')));
      final queued = await newOps(
        () => farm.animals.edit(
          from: opened,
          to: opened.copyWith(tagConflict: true, farmId: newId()),
        ),
      );
      expect(queued, isEmpty);
    });

    test('is newer than the value it replaces on a slow clock', () async {
      final id = await farm.animals.add(cow('1'));
      final ahead = now.add(const Duration(hours: 1));
      await (db.update(db.animals)..where((a) => a.id.equals(id))).write(
        AnimalsCompanion(fieldTs: Value({'notes': ahead})),
      );
      final opened = await animal(id);
      final queued = await newOps(
        () => farm.animals.edit(
          from: opened,
          to: opened.copyWith(notes: 'x'),
        ),
      );
      expect(queued.single.clientTs.isAfter(ahead), isTrue);
    });
  });

  group('deleting', () {
    test('an animal hides it and its weighings, once', () async {
      final id = await farm.animals.add(cow('1'), firstWeighing: kg(400, 25));
      final queued = await newOps(() async {
        await farm.animals.delete(id);
        await farm.animals.delete(id);
      });
      expect(queued.single.patch.keys, ['deleted_at']);
      expect((await animal(id)).deletedAt, isNotNull);
      expect(await farm.animals.watchAnimal(id).first, isNull);
      expect(await farm.animals.watchHerd().first, isEmpty);
      expect(
        await farm.weighings.watchDay(CalendarDate(2026, 12, 25)).first,
        isEmpty,
      );
    });

    test('the examples leaves the other animals', () async {
      await farm.animals.add(cow('1'));
      await farm.animals.add(cow('2', isExample: true));
      await farm.animals.add(cow('3', isExample: true));
      late int deleted;
      final queued = await newOps(
        () async => deleted = await farm.animals.deleteExamples(),
      );
      expect(deleted, 2);
      expect(queued, isEmpty);
      expect((await farm.animals.watchHerd().first).single.tag, '1');
    });
  });

  group('leaving', () {
    test('is one operation with the weighing after it', () async {
      final id = await farm.animals.add(cow('1'));
      final queued = await newOps(
        () => farm.animals.leave(
          id,
          date: CalendarDate(2026, 12, 25),
          reason: LeftReason.sold,
          salePrice: 450000,
          kg: 412.5,
        ),
      );
      expect(queued.map((o) => o.entity), [
        OpEntity.animals,
        OpEntity.weighings,
      ]);
      expect(queued.first.patch, {
        'left_date': '2026-12-25',
        'left_reason': 'sold',
        'sale_price': 450000,
      });
    });

    test('sends the day and the reason together', () async {
      final id = await farm.animals.add(cow('1'));
      Future<void> leave(int day) => farm.animals.leave(
        id,
        date: CalendarDate(2026, 12, day),
        reason: LeftReason.died,
      );
      await leave(24);
      final queued = await newOps(() async {
        await leave(25);
        await leave(25); // No change.
      });
      expect(queued.single.patch, {
        'left_date': '2026-12-25',
        'left_reason': 'died',
      });
      expect(queued.single.clientTs, (await animal(id)).fieldTs['left_reason']);
    });

    test('is undone without a new tag', () async {
      final id = await farm.animals.add(cow('1'));
      await farm.animals.leave(
        id,
        date: CalendarDate(2026, 12, 25),
        reason: LeftReason.lost,
      );
      final queued = await newOps(() => farm.animals.returnToHerd(id));
      expect(queued.single.patch, {'left_date': null, 'left_reason': null});
    });
  });

  test('a new tag is one operation', () async {
    final id = await farm.animals.add(cow('0412'));
    final queued = await newOps(() async {
      await farm.animals.setTag(id, '0517', inzh: 'KZL112345678');
      await farm.animals.setTag(id, '0517'); // No change.
    });
    expect(queued.single.patch, {
      'tag': '0517',
      'old_tags': ['0412'],
      'inzh': 'KZL112345678',
    });
  });

  group('a birth', () {
    AnimalDraft calf(String tag, {bool isExample = false}) => AnimalDraft(
      tag: tag,
      species: Species.cattle,
      sex: Sex.male,
      birthDate: CalendarDate(2026, 12, 25),
      motherTag: '0412',
      isExample: isExample,
    );

    test('sends the mother after the calf, once', () async {
      final mother = await farm.animals.add(cow('0412'));
      await farm.animals.setDueDate(mother, CalendarDate(2026, 12, 1));
      final queued = await newOps(() async {
        await farm.animals.add(calf('0412/1'), firstWeighing: kg(30, 25));
        await farm.animals.add(calf('0412/2')); // A twin.
      });
      expect(queued.map((o) => o.entity), [
        OpEntity.animals,
        OpEntity.animals,
        OpEntity.weighings,
        OpEntity.animals,
      ]);
      expect(queued[1].entityId, mother);
      expect(queued[1].patch, {'due_date': null});
      expect(queued[1].clientTs, (await animal(mother)).fieldTs['due_date']);
    });

    test('that is not saved changes nothing', () async {
      final mother = await farm.animals.add(cow('0412'));
      await farm.animals.setDueDate(mother, CalendarDate(2026, 12, 1));
      final queued = await newOps(
        () => expectLater(
          farm.animals.add(calf('0412/1'), firstWeighing: kg(0, 25)),
          throwsA(isA<InvalidWeightException>()),
        ),
      );
      expect(queued, isEmpty);
      expect((await animal(mother)).dueDate, isNotNull);
    });
  });

  group('an example', () {
    test('and its weighings are never sent', () async {
      final queued = await newOps(() async {
        final id = await farm.animals.add(
          cow('1', isExample: true),
          firstWeighing: kg(400, 1),
        );
        await farm.weighings.delete(await farm.weighings.add(id, kg(410, 25)));
        final opened = await animal(id);
        await farm.animals.edit(
          from: opened,
          to: opened.copyWith(motherTag: '7'),
        );
        expect((await animal(id)).motherTag, '7');
        await farm.animals.setTag(id, '3');
        await farm.animals.setDueDate(id, CalendarDate(2027, 4, 1));
        await farm.animals.leave(
          id,
          date: CalendarDate(2026, 12, 25),
          reason: LeftReason.sold,
          kg: 400,
        );
        await farm.animals.returnToHerd(id);
        await farm.animals.delete(id);
        await farm.animals.addBatch([cow('2', isExample: true)]);
      });
      expect(queued, isEmpty);
    });

    // Its changes were not sent, so the server would get a part of it.
    test('cannot become a real animal', () async {
      final opened = await animal(
        await farm.animals.add(cow('1', isExample: true)),
      );
      final queued = await newOps(
        () => farm.animals.edit(
          from: opened,
          to: opened.copyWith(isExample: false),
        ),
      );
      expect(queued, isEmpty);
      expect(await animal(opened.id), opened);
    });
  });

  group('weighings', () {
    test('history is by date, a day is by time of entry', () async {
      final a = await farm.animals.add(cow('1'));
      final b = await farm.animals.add(cow('2'));
      await farm.weighings.add(a, kg(410, 25));
      await farm.weighings.add(a, kg(390, 1));
      await farm.weighings.add(b, kg(500, 25));
      final history = await farm.weighings.watchHistory(a).first;
      expect(history.map((w) => w.kg), [410, 390]);
      final day = await farm.weighings
          .watchDay(CalendarDate(2026, 12, 25))
          .first;
      expect(day.map((w) => w.kg), [500, 410]);
    });

    test('are deleted once and never changed', () async {
      final a = await farm.animals.add(cow('1'));
      final id = await farm.weighings.add(a, kg(410, 25));
      final queued = await newOps(() async {
        await farm.weighings.delete(id);
        await farm.weighings.delete(id);
      });
      expect(queued.single.patch.keys, ['deleted_at']);
      expect(await farm.weighings.watchHistory(a).first, isEmpty);
      expect(await db.select(db.weighings).get(), hasLength(1));
    });

    test('are rounded like on the server', () async {
      final a = await farm.animals.add(cow('1'));
      await farm.weighings.add(a, kg(410.26, 25));
      expect((await farm.weighings.watchHistory(a).first).single.kg, 410.3);
      expect((await ops()).last.patch['kg'], 410.3);
    });

    test('from a photo need the version of the model', () async {
      final a = await farm.animals.add(cow('1'));
      await expectLater(
        farm.weighings.add(
          a,
          WeighingDraft(
            date: CalendarDate(2026, 12, 25),
            kg: 410,
            source: WeighingSource.photo,
            kgLow: 370,
            kgHigh: 450,
          ),
        ),
        throwsArgumentError,
      );
    });

    test('are refused when impossible, also with a new animal', () async {
      final a = await farm.animals.add(cow('1'));
      for (final bad in [0.0, 0.04, -1.0, 1499.96, 1500.0, double.nan]) {
        await expectLater(
          farm.weighings.add(a, kg(bad, 1)),
          throwsA(isA<InvalidWeightException>()),
        );
      }
      await expectLater(
        farm.animals.add(cow('2'), firstWeighing: kg(0, 1)),
        throwsA(isA<InvalidWeightException>()),
      );
      expect(await farm.animals.watchHerd().first, hasLength(1));
      expect(await ops(), hasLength(1));
    });
  });

  group('hay and settings', () {
    test('a norm changes only its group', () async {
      await farm.hay.setDaysOnHay(200);
      await farm.hay.setStock(900.54);
      await farm.hay.setNorm(AnimalGroup.sheep, 1.8);
      await farm.hay.setNorm(AnimalGroup.sheep, 1.8); // No change.
      final hay = await farm.hay.watch().first;
      final today = CalendarDate.onFarm(now);
      expect((hay.daysOnHay, hay.stockT), (200, 900.54));
      expect(hay.norms.of(AnimalGroup.sheep, today), 1.8);
      expect(hay.norms.of(AnimalGroup.cow, today), 10);
      expect(hay.fieldTs.keys, [
        'days_on_hay',
        'stock_t',
        'stock_date',
        'norms.sheep@2026-12-25',
      ]);
      expect((await ops()).map((o) => o.patch), [
        {'days_on_hay': 200},
        {'stock_t': 900.54, 'stock_date': '2026-12-25'},
        {
          'norms': {'sheep@2026-12-25': 1.8},
        },
      ]);
    });

    test('a winter and frost are sent with their days', () async {
      await farm.hay.setFeedingFrom(CalendarDate(2026, 11, 1));
      await farm.hay.setFrostPercent(20);
      now = now.add(const Duration(days: 7));
      final queued = await newOps(() async {
        await farm.hay.setFrostPercent(0);
        await farm.hay.setDaysOnHay(150);
        await farm.hay.setFeedingFrom(CalendarDate(2026, 11, 15));
      });
      expect(queued.map((o) => o.patch), [
        {
          'frost': {'2027-01-01': 0},
        },
        {
          'days_on_hay': 150,
          'winters': {'2026-11-01': 150},
        },
        {
          'winters': {'2026-11-01': 0, '2026-11-15': 150},
        },
      ]);
      expect((await farm.hay.watch().first).fieldTs, {
        'winters.2026-11-01': queued.last.clientTs,
        'winters.2026-11-15': queued.last.clientTs,
        'frost.2026-12-25': isA<DateTime>(),
        'frost.2027-01-01': queued.first.clientTs,
        'days_on_hay': queued[1].clientTs,
      });
    });

    test('the same stock on another day is sent with its day', () async {
      await farm.hay.setStock(300);
      now = now.add(const Duration(days: 7));
      final queued = await newOps(() => farm.hay.setStock(300));
      expect(queued.single.patch, {
        'stock_t': 300.0,
        'stock_date': '2027-01-01',
      });
    });

    // This phone may not know yet what the others did with the herd.
    test('what is left of the stock is never sent', () async {
      await farm.animals.add(cow('1'));
      await farm.hay.setFeedingFrom(CalendarDate(2026, 12, 1));
      await farm.hay.setStock(1);
      now = now.add(const Duration(days: 7));
      final queued = await newOps(() async {
        await farm.hay.setNorm(AnimalGroup.cow, 12);
        await farm.hay.setNorm(AnimalGroup.cow, 12.5); // Typed digit by digit.
        await farm.hay.setFrostPercent(30);
        await farm.hay.setFeedingFrom(CalendarDate(2027, 11, 1));
      });
      expect(queued.map((o) => o.patch), [
        {
          'norms': {'cow@2027-01-01': 12.0},
        },
        {
          'norms': {'cow@2027-01-01': 12.5},
        },
        {
          'frost': {'2027-01-01': 30},
        },
        {
          'winters': {'2026-12-01': 31, '2027-11-01': 180},
        },
      ]);
    });

    test('impossible numbers are refused', () async {
      await expectLater(() => farm.hay.setDaysOnHay(367), throwsRangeError);
      await expectLater(() => farm.hay.setStock(-1), throwsArgumentError);
      await expectLater(
        () => farm.hay.setStock(double.infinity),
        throwsArgumentError,
      );
      await expectLater(
        () => farm.hay.setNorm(AnimalGroup.cow, double.nan),
        throwsArgumentError,
      );
      await expectLater(() => farm.farm.rename(' '), throwsArgumentError);
      await expectLater(
        () => farm.farm.saveSettings(const FarmSettings(calfUntilMonths: -1)),
        throwsRangeError,
      );
    });

    test('only changed settings are sent', () async {
      await farm.farm.rename(' Сая ');
      await farm.farm.rename('Сая');
      await farm.farm.saveSettings(const FarmSettings(heiferUntilMonths: 28));
      await farm.farm.saveSettings(const FarmSettings(heiferUntilMonths: 28));
      final saved = await farm.farm.watch().first;
      expect((saved.name, saved.settings.heiferUntilMonths), ('Сая', 28));
      expect(saved.fieldTs.keys, ['name', 'settings.heifer_until_months']);
      expect((await ops()).map((o) => o.patch), [
        {'name': 'Сая'},
        {
          'settings': {'heifer_until_months': 28},
        },
      ]);
    });
  });

  test('every queued operation matches the contract', () async {
    final id = await farm.animals.add(
      AnimalDraft(
        tag: 'Қ-961',
        species: Species.cattle,
        sex: Sex.female,
        birthDate: CalendarDate(2021, 10, 25),
      ),
      firstWeighing: WeighingDraft(
        date: CalendarDate(2026, 12, 25),
        kg: 410,
        source: WeighingSource.photo,
        kgLow: 370,
        kgHigh: 450,
        modelVersion: 'v1',
        measurements: const Measurements(
          distanceM: 2.8,
          angleDeg: 6.5,
          depthValidRatio: 0.91,
          framesUsed: 3,
          quality: 0.87,
        ),
      ),
    );
    final opened = await animal(id);
    await farm.animals.edit(
      from: opened,
      to: opened.copyWith(notes: 'Хромает', birthDate: null),
    );
    await farm.weighings.delete(await farm.weighings.add(id, kg(400, 1)));
    await farm.animals.setDueDate(id, CalendarDate(2027, 4, 1));
    await farm.animals.setTag(
      id,
      '0517',
      inzh: 'KZL112345678',
      registeredDate: CalendarDate(2026, 12, 25),
    );
    await farm.animals.leave(
      id,
      date: CalendarDate(2026, 12, 25),
      reason: LeftReason.sold,
      salePrice: 450000,
      kg: 412.5,
    );
    await farm.animals.returnToHerd(id, tag: '0999');
    await farm.animals.delete(id);
    await farm.hay.setNorm(AnimalGroup.cow, 11);
    await farm.hay.setFeedingFrom(CalendarDate(2026, 11, 15));
    await farm.hay.setStock(75.25);
    await farm.hay.setBaleKg(250);
    await farm.hay.setFrostPercent(20);
    await farm.farm.saveSettings(const FarmSettings(calfUntilMonths: 10));

    final schema = jsonDecode(
      File('../contracts/sync.schema.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final op = JsonSchema.create({
      r'$schema': schema[r'$schema'],
      r'$defs': schema[r'$defs'],
      r'$ref': r'#/$defs/op',
    });
    final queued = await ops();
    expect(queued, hasLength(17));
    for (final queuedOp in queued) {
      final json = jsonDecode(jsonEncode(queuedOp.toJson()));
      expect(op.validate(json).errors, isEmpty, reason: '$json');
    }
    expect(queued.map((o) => o.opId).toSet(), hasLength(17));
    expect(queued.map((o) => o.deviceId).toSet(), hasLength(1));
  });
}

Insertable<Animal> _copy(Animal a, {required String id}) =>
    AnimalsCompanion.insert(
      id: id,
      farmId: a.farmId,
      tag: a.tag,
      tagTemp: a.tagTemp,
      oldTags: a.oldTags,
      species: a.species,
      sex: a.sex,
      birthApprox: a.birthApprox,
      isExample: a.isExample,
      tagConflict: true,
      fieldTs: a.fieldTs,
      updatedAt: a.updatedAt,
    );
