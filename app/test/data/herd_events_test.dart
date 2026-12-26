import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/local/local_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/data/repositories/hay_repository.dart';
import 'package:app/data/repositories/weighing_repository.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Farm = ({
  AnimalRepository animals,
  WeighingRepository weighings,
  HayRepository hay,
});

/// Tags, calving, leaving and hay. The farm in memory must do the same as the
/// one in the database: screens are tested on the first and work on the second.
void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  DateTime Function() clock() {
    // 22:00 UTC is already the next day at the farm.
    var now = DateTime.utc(2026, 12, 24, 22);
    return () => now = now.add(const Duration(seconds: 1));
  }

  _tests('in memory', () async {
    final farm = FakeFarm(now: clock());
    return (animals: farm.animals, weighings: farm.weighings, hay: farm.hay);
  });
  _tests('in the database', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final farm = await LocalFarm.open(db, farmName: 'Ферма', now: clock());
    return (animals: farm.animals, weighings: farm.weighings, hay: farm.hay);
  });
}

void _tests(String name, Future<_Farm> Function() open) => group(name, () {
  late _Farm farm;
  setUp(() async => farm = await open());

  final today = CalendarDate(2026, 12, 25);
  AnimalDraft cow(String tag, {bool tagTemp = false}) => AnimalDraft(
    tag: tag,
    tagTemp: tagTemp,
    species: Species.cattle,
    sex: Sex.female,
  );
  Future<Animal> animal(String id) async =>
      (await farm.animals.watchAnimal(id).first)!;
  Future<List<String>> herd() async => [
    for (final e in await farm.animals.watchHerd().first) e.tag,
  ];

  test('a new animal keeps everything from its draft', () async {
    final id = await farm.animals.add(
      AnimalDraft(
        tag: '0412/1',
        tagTemp: true,
        species: Species.cattle,
        sex: Sex.male,
        birthDate: CalendarDate(2026, 12, 20),
        motherTag: '0412',
        sireTag: 'Батыр',
        sireNo: '398000123',
        inzh: 'KZL112345678',
        registeredDate: CalendarDate(2026, 12, 24),
        ibsprNo: '398000961',
        dueDate: CalendarDate(2027, 4, 1),
        purchaseDate: CalendarDate(2026, 12, 23),
        notes: 'x',
      ),
    );
    final a = await animal(id);
    expect((a.tag, a.tagTemp), ('0412/1', true));
    expect(a.oldTags, isEmpty);
    expect(
      (a.motherTag, a.sireTag, a.sireNo, a.notes),
      ('0412', 'Батыр', '398000123', 'x'),
    );
    expect(
      (a.inzh, a.registeredDate, a.ibsprNo),
      ('KZL112345678', CalendarDate(2026, 12, 24), '398000961'),
    );
    expect(
      (a.dueDate, a.purchaseDate),
      (CalendarDate(2027, 4, 1), CalendarDate(2026, 12, 23)),
    );
    final entry = (await farm.animals.watchHerd().first).single;
    expect((entry.tagTemp, entry.inzh), (true, 'KZL112345678'));
    expect(entry.oldTags, isEmpty);
    expect(
      (entry.motherTag, entry.sireTag, entry.sireNo),
      ('0412', 'Батыр', '398000123'),
    );
    expect((entry.dueDate, entry.purchaseDate), (a.dueDate, a.purchaseDate));
  });

  group('a tag', () {
    test('instead of a temporary number', () async {
      final id = await farm.animals.add(cow('0412/1', tagTemp: true));
      await farm.animals.setTag(
        id,
        ' 0517 ',
        inzh: 'KZL112345678',
        registeredDate: today,
      );
      final a = await animal(id);
      expect((a.tag, a.tagTemp), ('0517', false));
      expect(a.oldTags, isEmpty);
      expect((a.inzh, a.registeredDate), ('KZL112345678', today));
    });

    test('instead of a lost one is remembered', () async {
      final id = await farm.animals.add(cow('0412'));
      await farm.animals.setTag(id, '0517', inzh: 'KZL112345678');
      await farm.animals.setTag(id, '0999');
      final a = await animal(id);
      expect(a.tag, '0999');
      expect(a.oldTags, ['0412', '0517']);
      expect(a.inzh, 'KZL112345678', reason: 'not given, so not changed');
      final entry = (await farm.animals.watchHerd().first).single;
      expect(entry.oldTags, ['0412', '0517']);
    });

    test('that comes back is no longer an old one', () async {
      final id = await farm.animals.add(cow('0412'));
      await farm.animals.setTag(id, '0517');
      await farm.animals.setTag(id, '0412');
      expect((await animal(id)).oldTags, ['0517']);
    });

    test('must be free and not empty', () async {
      await farm.animals.add(cow('0517'));
      final id = await farm.animals.add(cow('0412'));
      await expectLater(
        farm.animals.setTag(id, '0517'),
        throwsA(isA<TagTakenException>()),
      );
      await expectLater(
        farm.animals.setTag(id, ' '),
        throwsA(isA<EmptyTagException>()),
      );
      expect((await animal(id)).tag, '0412');
    });
  });

  test('of an expected calving only the month is kept', () async {
    final id = await farm.animals.add(cow('0412'));
    await farm.animals.setDueDate(id, CalendarDate(2027, 4, 18));
    expect((await animal(id)).dueDate, CalendarDate(2027, 4, 1));
    await farm.animals.setDueDate(id, null);
    expect((await animal(id)).dueDate, isNull);
  });

  group('an animal that left', () {
    test('is out of the herd with its history and price', () async {
      await farm.animals.add(cow('1'));
      final id = await farm.animals.add(
        cow('2'),
        firstWeighing: WeighingDraft(date: CalendarDate(2026, 11, 1), kg: 380),
      );
      await farm.animals.leave(
        id,
        date: today,
        reason: LeftReason.sold,
        salePrice: 450000,
        kg: 412.5,
      );
      expect(await herd(), ['1']);
      final a = await animal(id);
      expect(
        (a.leftDate, a.leftReason, a.salePrice),
        (today, LeftReason.sold, 450000),
      );
      expect(
        [
          for (final w in await farm.weighings.watchHistory(id).first)
            (w.date, w.kg, w.source),
        ],
        [
          (today, 412.5, WeighingSource.scale),
          (CalendarDate(2026, 11, 1), 380.0, WeighingSource.scale),
        ],
      );
      final entry = (await farm.animals.watchLeft().first).single;
      expect(
        (entry.id, entry.leftDate, entry.leftReason, entry.salePrice),
        (id, today, LeftReason.sold, 450000),
      );
      expect(entry.lastWeighing?.kg, 412.5);
      expect(await farm.weighings.watchDay(today).first, isEmpty);
    });

    test('has a price only when it was sold', () async {
      final id = await farm.animals.add(cow('1'));
      await farm.animals.leave(
        id,
        date: today,
        reason: LeftReason.sold,
        salePrice: 450000,
      );
      await farm.animals.leave(
        id,
        date: CalendarDate(2026, 12, 24),
        reason: LeftReason.slaughtered,
        salePrice: 450000,
      );
      final a = await animal(id);
      expect(
        (a.leftDate, a.leftReason, a.salePrice),
        (CalendarDate(2026, 12, 24), LeftReason.slaughtered, null),
      );
    });

    test('is not saved with an impossible weight or price', () async {
      final id = await farm.animals.add(cow('1'));
      await expectLater(
        farm.animals.leave(id, date: today, reason: LeftReason.sold, kg: 0),
        throwsA(isA<InvalidWeightException>()),
      );
      await expectLater(
        () => farm.animals.leave(
          id,
          date: today,
          reason: LeftReason.sold,
          salePrice: -1,
        ),
        throwsRangeError,
      );
      expect(await herd(), ['1']);
    });

    test('leaves its number to another one', () async {
      final sold = await farm.animals.add(cow('1'));
      await farm.animals.leave(sold, date: today, reason: LeftReason.sold);
      expect(await farm.animals.findByTag('1'), isNull);
      final id = await farm.animals.add(cow('1'));
      expect((await farm.animals.findByTag('1'))?.id, id);
      final batch = await farm.animals.addBatch([cow('1'), cow('2')]);
      expect((batch.added, batch.skipped), (1, 1));
    });

    test('comes back to the herd', () async {
      final id = await farm.animals.add(cow('1'));
      await farm.animals.leave(
        id,
        date: today,
        reason: LeftReason.sold,
        salePrice: 1,
      );
      await farm.animals.returnToHerd(id);
      expect(await herd(), ['1']);
      expect(await farm.animals.watchLeft().first, isEmpty);
      final a = await animal(id);
      expect((a.leftDate, a.leftReason, a.salePrice), (null, null, null));
    });

    test('comes back with another number when its own is taken', () async {
      final id = await farm.animals.add(cow('1'));
      await farm.animals.leave(id, date: today, reason: LeftReason.lost);
      await farm.animals.add(cow('1'));
      await expectLater(
        farm.animals.returnToHerd(id),
        throwsA(isA<TagTakenException>()),
      );
      await farm.animals.returnToHerd(id, tag: '2');
      final a = await animal(id);
      expect((a.tag, a.leftDate), ('2', null));
      expect(a.oldTags, ['1']);
    });

    test('keeps a temporary number temporary when it comes back', () async {
      final id = await farm.animals.add(cow('0412/1', tagTemp: true));
      await farm.animals.leave(id, date: today, reason: LeftReason.lost);
      await farm.animals.returnToHerd(id, tag: '0412/2');
      final a = await animal(id);
      expect((a.tag, a.tagTemp), ('0412/2', true));
      expect(a.oldTags, isEmpty);
    });

    test('can be edited and deleted, the last to leave goes first', () async {
      final first = await farm.animals.add(cow('1'));
      final second = await farm.animals.add(cow('2'));
      final third = await farm.animals.add(cow('3'));
      await farm.animals.leave(second, date: today, reason: LeftReason.died);
      await farm.animals.leave(third, date: today, reason: LeftReason.died);
      await farm.animals.leave(
        first,
        date: CalendarDate(2026, 12, 1),
        reason: LeftReason.died,
      );
      Future<List<String>> left() async => [
        for (final e in await farm.animals.watchLeft().first) e.id,
      ];
      expect(await left(), [third, second, first]);
      final opened = await animal(first);
      await farm.animals.edit(
        from: opened,
        to: opened.copyWith(notes: 'x'),
      );
      expect((await animal(first)).notes, 'x');
      await farm.animals.delete(first);
      expect(await left(), [third, second]);
    });

    test('goes away with the other examples', () async {
      final id = await farm.animals.add(
        const AnimalDraft(
          tag: '9001',
          species: Species.cattle,
          sex: Sex.female,
          isExample: true,
        ),
      );
      await farm.animals.leave(id, date: today, reason: LeftReason.sold);
      expect(await farm.animals.deleteExamples(), 1);
      expect(await farm.animals.watchLeft().first, isEmpty);
    });
  });

  group('hay', () {
    test('stock is kept to a kilogram with the day it was entered', () async {
      expect((await farm.hay.watch().first).stockDate, isNull);
      await farm.hay.setStock(0.2504);
      final hay = await farm.hay.watch().first;
      expect((hay.stockT, hay.stockDate), (0.25, today));
    });

    test('has a first day, a weight of a bale and an addition', () async {
      await farm.hay.setFeedingFrom(CalendarDate(2026, 11, 15));
      await farm.hay.setBaleKg(250);
      await farm.hay.setFrostPercent(20);
      final hay = await farm.hay.watch().first;
      expect(
        (hay.feedingFrom, hay.baleKg, hay.frostPercent),
        (CalendarDate(2026, 11, 15), 250, 20),
      );
      await farm.hay.setFeedingFrom(null);
      await farm.hay.setBaleKg(null);
      final cleared = await farm.hay.watch().first;
      expect((cleared.feedingFrom, cleared.baleKg), (null, null));
    });

    test('refuses impossible numbers', () async {
      for (final bad in [0, 2001]) {
        await expectLater(() => farm.hay.setBaleKg(bad), throwsRangeError);
      }
      for (final bad in [-1, 101]) {
        await expectLater(
          () => farm.hay.setFrostPercent(bad),
          throwsRangeError,
        );
      }
    });
  });
});
