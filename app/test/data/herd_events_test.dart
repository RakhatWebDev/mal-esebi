import 'package:app/data/fakes/fake_farm.dart';
import 'package:app/data/local/local_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/data/repositories/farm_repository.dart';
import 'package:app/data/repositories/hay_repository.dart';
import 'package:app/data/repositories/weighing_repository.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/hay.dart';
import 'package:app/domain/models/models.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Farm = ({
  AnimalRepository animals,
  WeighingRepository weighings,
  HayRepository hay,
  FarmRepository farm,
});

/// Tags, calving, leaving and hay. The farm in memory must do the same as the
/// one in the database: screens are tested on the first and work on the second.
void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  _tests('in memory', (now) async {
    final farm = FakeFarm(now: now);
    return (
      animals: farm.animals,
      weighings: farm.weighings,
      hay: farm.hay,
      farm: farm.farm,
    );
  });
  _tests('in the database', (now) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final farm = await LocalFarm.open(db, farmName: 'Ферма', now: now);
    return (
      animals: farm.animals,
      weighings: farm.weighings,
      hay: farm.hay,
      farm: farm.farm,
    );
  });
}

void _tests(
  String name,
  Future<_Farm> Function(DateTime Function() now) open,
) => group(name, () {
  late DateTime now;
  late _Farm farm;
  setUp(() async {
    // 22:00 UTC is already the next day at the farm.
    now = DateTime.utc(2026, 12, 24, 22);
    farm = await open(() => now = now.add(const Duration(seconds: 1)));
  });
  void wait({required int days}) => now = now.add(Duration(days: days));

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
    expect(entry.registeredDate, a.registeredDate);
    expect(entry.oldTags, isEmpty);
    expect(
      (entry.motherTag, entry.sireTag, entry.sireNo),
      ('0412', 'Батыр', '398000123'),
    );
    expect((entry.dueDate, entry.purchaseDate), (a.dueDate, a.purchaseDate));
  });

  group('what a list has about animals of the herd', () {
    AnimalDraft found({String? mother}) => AnimalDraft(
      tag: '1',
      species: Species.sheep,
      sex: Sex.male,
      inzh: 'KZL112345678',
      birthDate: CalendarDate(2020, 4, 1),
      motherTag: mother,
      registeredDate: CalendarDate(2020, 4, 20),
    );

    test('goes to the cards where it is missing', () async {
      final empty = await farm.animals.add(cow('0412'));
      final filled = await farm.animals.add(
        AnimalDraft(
          tag: '0413',
          species: Species.cattle,
          sex: Sex.female,
          inzh: 'KZL112345679',
          birthDate: CalendarDate(2021, 1, 1),
          motherTag: '0400',
          registeredDate: today,
        ),
      );
      final other = await animal(await farm.animals.add(cow('0414')));

      final changed = await farm.animals.completeBatch({
        filled: found(mother: '0399'),
        empty: found(mother: '0399'),
      });
      expect(changed, 1);
      final a = await animal(empty);
      expect((a.tag, a.species, a.sex), ('0412', Species.cattle, Sex.female));
      expect((a.inzh, a.motherTag), ('KZL112345678', '0399'));
      expect(a.birthDate, CalendarDate(2020, 4, 1));
      expect(a.registeredDate, CalendarDate(2020, 4, 20));
      final b = await animal(filled);
      expect((b.inzh, b.motherTag), ('KZL112345679', '0400'));
      expect(
        (b.birthDate, b.registeredDate),
        (CalendarDate(2021, 1, 1), today),
      );
      expect(await animal(other.id), other);

      expect(await farm.animals.completeBatch({empty: found()}), 0);
      expect(await farm.animals.completeBatch({}), 0);
    });

    test('has an exact date instead of an approximate one', () async {
      final id = await farm.animals.add(
        AnimalDraft(
          tag: '0412',
          species: Species.cattle,
          sex: Sex.female,
          birthDate: CalendarDate(2020, 6, 25),
          birthApprox: true,
        ),
      );
      await farm.animals.completeBatch({id: found()});
      final a = await animal(id);
      expect((a.birthDate, a.birthApprox), (CalendarDate(2020, 4, 1), false));
    });

    test('does not come back when a person has erased it', () async {
      final id = await farm.animals.add(
        AnimalDraft(
          tag: '0412',
          species: Species.cattle,
          sex: Sex.female,
          birthDate: CalendarDate(2020, 4, 1),
          motherTag: '0399',
        ),
      );
      final a = await animal(id);
      await farm.animals.edit(
        from: a,
        to: a.copyWith(birthDate: null, motherTag: null),
      );
      expect(await farm.animals.completeBatch({id: found(mother: '0399')}), 1);
      final after = await animal(id);
      expect((after.birthDate, after.motherTag), (null, null));
      expect(after.inzh, 'KZL112345678');
    });

    test('does not change examples and animals that left', () async {
      final example = await farm.animals.add(
        const AnimalDraft(
          tag: '9001',
          species: Species.cattle,
          sex: Sex.female,
          isExample: true,
        ),
      );
      final left = await farm.animals.add(cow('0412'));
      await farm.animals.leave(left, date: today, reason: LeftReason.sold);
      final deleted = await farm.animals.add(cow('0413'));
      await farm.animals.delete(deleted);

      final changed = await farm.animals.completeBatch({
        for (final id in [example, left, deleted, 'nobody']) id: found(),
      });
      expect(changed, 0);
      expect((await animal(example)).inzh, isNull);
      expect((await animal(left)).inzh, isNull);
    });

    test('does not mean that the mother has calved', () async {
      final mother = await farm.animals.add(cow('0400'));
      await farm.animals.setDueDate(mother, today);
      final calf = await farm.animals.add(cow('0412'));
      await farm.animals.completeBatch({
        calf: AnimalDraft(
          tag: '1',
          species: Species.cattle,
          sex: Sex.female,
          birthDate: today,
          motherTag: '0400',
        ),
      });
      expect((await animal(calf)).motherTag, '0400');
      expect((await animal(mother)).dueDate, isNotNull);
    });

    test('goes in parts of 300 animals', () async {
      expect(
        () => farm.animals.completeBatch({
          for (var i = 0; i <= AnimalRepository.maxBatch; i++) '$i': found(),
        }),
        throwsArgumentError,
      );
    });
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

  group('a birth', () {
    final april = CalendarDate(2027, 4, 1);
    AnimalDraft calf(
      String tag, {
      String? mother = '0412',
      CalendarDate? born,
      bool isExample = false,
    }) => AnimalDraft(
      tag: tag,
      species: Species.cattle,
      sex: Sex.male,
      motherTag: mother,
      birthDate: born,
      isExample: isExample,
    );
    Future<String> expecting(String tag) async {
      final id = await farm.animals.add(cow(tag));
      await farm.animals.setDueDate(id, april);
      return id;
    }

    test('clears the month in which the mother was expected', () async {
      final mother = await expecting('0412');
      final other = await expecting('0413');
      await farm.animals.add(calf('0412/1', born: CalendarDate(2027, 3, 28)));
      expect((await animal(mother)).dueDate, isNull);
      expect((await animal(other)).dueDate, april);
    });

    test('finds the mother by an old tag, also after she left', () async {
      final mother = await expecting('0412');
      await farm.animals.setTag(mother, '0517');
      await farm.animals.leave(mother, date: today, reason: LeftReason.died);
      await farm.animals.add(calf('0412/1', born: today));
      expect((await animal(mother)).dueDate, isNull);
    });

    test('in a list clears it for every mother', () async {
      final mothers = [await expecting('0412'), await expecting('0413')];
      final missed = await expecting('0414');
      final result = await farm.animals.addBatch([
        calf('1', born: today),
        calf('2', born: today, mother: '0413'),
        calf('0412', born: today, mother: '0414'), // The number is taken.
      ]);
      expect((result.added, result.skipped), (2, 1));
      for (final id in mothers) {
        expect((await animal(id)).dueDate, isNull);
      }
      expect((await animal(missed)).dueDate, april);
    });

    test('of another year, on an unknown day or in an example '
        'leaves it', () async {
      final mother = await expecting('0412');
      await farm.animals.add(calf('1', born: CalendarDate(2025, 4, 10)));
      await farm.animals.add(calf('2'));
      await farm.animals.add(calf('3', born: today, isExample: true));
      await farm.animals.add(calf('4', born: today, mother: null));
      expect((await animal(mother)).dueDate, april);
    });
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
      expect(hay.winters, {CalendarDate(2026, 11, 15): 180});
      expect(hay.frost, {today: 20});
      expect(hay.baleKg, 250);
      await farm.hay.setFeedingFrom(null);
      await farm.hay.setBaleKg(null);
      final cleared = await farm.hay.watch().first;
      expect(cleared.winters, {CalendarDate(2026, 11, 15): 0});
      expect(cleared.baleKg, isNull);
    });

    group('that was already eaten', () {
      late (double, CalendarDate) entered;
      Future<HayPlan> plan() async {
        final hay = await farm.hay.watch().first;
        expect((hay.stockT, hay.stockDate), entered, reason: 'by a person');
        return hayPlan(
          hay,
          herd: await farm.animals.watchHerd().first,
          left: await farm.animals.watchLeft().first,
          settings: (await farm.farm.watch().first).settings,
          today: CalendarDate.onFarm(now),
        );
      }

      setUp(() async {
        await farm.animals.add(cow('1'));
        final sold = await farm.animals.add(cow('2'));
        await farm.hay.setStock(1);
        entered = (1, today);
        await farm.hay.setFeedingFrom(CalendarDate(2026, 11, 15));
        await farm.animals.leave(
          sold,
          date: CalendarDate(2026, 12, 28),
          reason: LeftReason.sold,
        );
        wait(days: 7);
      });

      // One cow ate 10 kg for 7 days, the other one for 3.
      test('stays so with a new norm', () async {
        expect((await plan()).stockT, 0.9);
        await farm.hay.setNorm(AnimalGroup.cow, 20);
        expect(((await plan()).stockT, (await plan()).dailyT), (0.9, 0.02));
        wait(days: 1);
        expect((await plan()).stockT, 0.88);
      });

      test('stays so with an addition for frost', () async {
        await farm.hay.setFrostPercent(30);
        expect((await plan()).stockT, 0.9);
        wait(days: 10);
        await farm.hay.setFrostPercent(0);
        expect(((await plan()).stockT, (await plan()).dailyT), (0.77, 0.01));
      });

      test('is counted by the groups that the farm has set', () async {
        await farm.animals.add(
          AnimalDraft(
            tag: '3',
            species: Species.cattle,
            sex: Sex.female,
            birthDate: CalendarDate(2026, 6, 1),
          ),
        );
        expect((await plan()).stockT, 0.879, reason: 'a calf eats 3 kg');
        await farm.farm.saveSettings(const FarmSettings(calfUntilMonths: 0));
        expect((await plan()).stockT, 0.851, reason: 'a heifer eats 7 kg');
      });

      // In 20 days one cow ate 200 kg, the other one 30.
      group('in a winter that is over', () {
        setUp(() async {
          await farm.hay.setDaysOnHay(60);
          wait(days: 200);
          expect((await plan()).stockT, 0.77);
        });

        test('does not come back with the next one', () async {
          await farm.hay.setFeedingFrom(CalendarDate(2027, 11, 15));
          expect((await plan()).stockT, 0.77);
          await farm.hay.setDaysOnHay(180);
          final next = await plan();
          expect((next.stockT, next.daysOnHay), (0.77, 180));
        });

        test('nor when it has already begun', () async {
          await farm.hay.setFeedingFrom(CalendarDate(2027, 7, 10));
          expect((await plan()).stockT, 0.67, reason: '10 days of one cow');
        });

        test('nor with the days of the next one', () async {
          await farm.hay.setDaysOnHay(180);
          expect((await plan()).stockT, 0.77);
        });

        test('is not taken off a new stock', () async {
          await farm.hay.setStock(5);
          entered = (5, CalendarDate(2027, 7, 20));
          await farm.hay.setFeedingFrom(CalendarDate(2027, 11, 15));
          expect((await plan()).stockT, 5);
        });
      });

      test('is counted anew when the first day is corrected', () async {
        await farm.hay.setFeedingFrom(CalendarDate(2026, 12, 30));
        expect((await plan()).stockT, 0.98);
      });

      test('is counted once when the days are corrected with it', () async {
        await farm.hay.setFeedingFrom(CalendarDate(2026, 12, 28), days: 3);
        final hay = await farm.hay.watch().first;
        expect(hay.winters, {
          CalendarDate(2026, 11, 15): 0,
          CalendarDate(2026, 12, 28): 3,
        });
        expect(hay.daysOnHay, 3);
        expect((await plan()).stockT, 0.97);
      });

      // With the first digits of 150 the winter looks as if it was over.
      test('is the same after days on hay typed digit by digit', () async {
        await farm.hay.setFeedingFrom(CalendarDate(2026, 12, 10));
        for (final days in [18, 1, 15, 150]) {
          await farm.hay.setDaysOnHay(days);
        }
        expect((await plan()).stockT, 0.9);
      });
    });

    test('refuses impossible numbers', () async {
      for (final bad in [0, 2001]) {
        await expectLater(() => farm.hay.setBaleKg(bad), throwsRangeError);
      }
      for (final bad in [-1, 367]) {
        await expectLater(
          () => farm.hay.setFeedingFrom(today, days: bad),
          throwsRangeError,
        );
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
