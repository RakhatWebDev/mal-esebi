@Tags(['server'])
library;

import 'dart:io';
import 'dart:math';

import 'package:app/data/local/local_farm.dart';
import 'package:app/data/local/rows.dart';
import 'package:app/data/remote/auth_client.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/hay.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/sync/farm_sync.dart';
import 'package:app/sync/sync_api.dart';
import 'package:app/sync/sync_store.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../sync/status_text.dart';
import 'local_server.dart';

void main() {
  late SupabaseClient ownerClient;
  late SupabaseClient workerClient;
  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    ownerClient = await signInAsOwner();
    workerClient = await signInAsWorker();
  });
  tearDownAll(() async {
    await ownerClient.dispose();
    await workerClient.dispose();
  });

  late DateTime Function() now;
  late _Phone owner;
  late _Phone worker;
  setUp(() async {
    now = DateTime.now;
    owner = await _Phone.start(ownerClient, now: () => now());
    final farm = await owner.createFarm();
    worker = await _Phone.start(workerClient, now: () => now());
    await worker.joinFarm(farm.joinCode!);
  });
  tearDown(() async {
    await owner.close();
    await worker.close();
  });

  /// Both phones and the server end with the same rows.
  Future<void> expectSame() async {
    final onOwner = await owner.rows();
    expect(await worker.rows(), onOwner);
    expect(await owner.rowsOnServer(), onOwner);
    for (final phone in [owner, worker]) {
      expect(phone.status, 'saved');
    }
  }

  Future<void> exchangeAndGoOffline() async {
    await owner.online();
    await worker.online();
    owner.goOffline();
    worker.goOffline();
  }

  /// The two people work without a network, then their phones get it again:
  /// once the owner first and once the worker first. The outcome must not
  /// depend on it.
  void bothOffline(
    String what, {
    required Future<void> Function(String cowId) work,
    required Future<void> Function(String cowId) outcome,
  }) {
    for (final ownerFirst in [true, false]) {
      test(
        '$what, the ${ownerFirst ? 'owner' : 'worker'} is back first',
        () async {
          final cowId = await owner.addCow('0412');
          await exchangeAndGoOffline();

          await work(cowId);
          final [first, second] = ownerFirst
              ? [owner, worker]
              : [worker, owner];
          await first.online();
          await second.online();
          await first.online();

          await outcome(cowId);
          await expectSame();
        },
      );
    }
  }

  bothOffline(
    'different records',
    work: (cowId) async {
      await owner.addCow('0413', kg: 410);
      await owner.farm.hay.setStock(120.25);
      await owner.farm.hay.setBaleKg(250);
      await owner.farm.hay.setNorm(AnimalGroup.cow, 12);
      await owner.farm.farm.rename('Ақжол');
      await worker.addCow('0414', kg: 395.5);
      await worker.weigh(cowId, 402);
      await worker.farm.hay.setDaysOnHay(170);
      await worker.farm.hay.setFeedingFrom(CalendarDate(2026, 11, 15));
      await worker.farm.hay.setFrostPercent(10);
      await worker.farm.hay.setNorm(AnimalGroup.sheep, 2);
    },
    outcome: (cowId) async {
      final herd = await worker.farm.animals.watchHerd().first;
      expect(
        {for (final a in herd) a.tag: a.lastWeighing?.kg},
        {'0412': 402, '0413': 410, '0414': 395.5},
      );
      final hay = await owner.farm.hay.watch().first;
      expect((hay.stockT, hay.baleKg), (120.25, 250));
      final today = hay.stockDate!;
      expect((hay.daysOnHay, hay.frostOn(today)), (170, 10));
      expect(hay.winters, {CalendarDate(2026, 11, 15): 170});
      expect(hay.norms.of(AnimalGroup.cow, today), 12);
      expect(hay.norms.of(AnimalGroup.sheep, today), 2);
      expect((await worker.farm.farm.watch().first).name, 'Ақжол');
    },
  );

  bothOffline(
    'hay, when the worker does not know that the steers were sold',
    work: (cowId) async {
      now = () => DateTime.utc(2026, 12, 1, 5);
      await owner.farm.animals.addBatch([
        for (var n = 0; n < 100; n++) _steer('${1000 + n}'),
      ]);
      await owner.farm.hay.setStock(100);
      await owner.farm.hay.setFeedingFrom(CalendarDate(2026, 11, 15));
      await exchangeAndGoOffline();

      final herd = await owner.farm.animals.watchHerd().first;
      for (final steer in herd.where((a) => a.sex == Sex.male)) {
        await owner.farm.animals.leave(
          steer.id,
          date: CalendarDate(2026, 12, 5),
          reason: LeftReason.sold,
        );
      }
      now = () => DateTime.utc(2026, 12, 10, 5);
      await worker.farm.hay.setNorm(AnimalGroup.cow, 12);
      await worker.farm.hay.setFrostPercent(20);
    },
    outcome: (cowId) async {
      // 100 steers for 4 days, the cow for 9 days and for 1 day in frost.
      const eatenKg = 100 * 4 * 6 + 9 * 10 + 12 * 1.2;
      for (final phone in [owner, worker]) {
        final plan = await phone.hayPlanOn(CalendarDate(2026, 12, 11));
        expect(plan.stockT, 100 - eatenKg / 1000);
      }
    },
  );

  bothOffline(
    'the same field of one animal',
    work: (cowId) async {
      await worker.edit(cowId, (a) => a.copyWith(breed: 'ангус'));
      await owner.edit(cowId, (a) => a.copyWith(breed: 'герефорд'));
      await worker.edit(cowId, (a) => a.copyWith(breed: 'местная'));
    },
    outcome: (cowId) async {
      // The latest change wins, and not the latest to reach the server.
      expect((await owner.animal(cowId)).breed, 'местная');
    },
  );

  bothOffline(
    'different fields of one animal',
    work: (cowId) async {
      await owner.edit(cowId, (a) => a.copyWith(breed: 'герефорд'));
      await worker.edit(cowId, (a) => a.copyWith(notes: 'хромает'));
    },
    outcome: (cowId) async {
      final cow = await worker.animal(cowId);
      expect(cow.breed, 'герефорд');
      expect(cow.notes, 'хромает');
    },
  );

  bothOffline(
    'a list completes cards that a person has completed before it',
    work: (cowId) async {
      final about = await owner.farm.animals.add(
        AnimalDraft(
          tag: '0413',
          species: Species.cattle,
          sex: Sex.female,
          birthDate: CalendarDate(2023, 7, 2),
          birthApprox: true,
        ),
      );
      await exchangeAndGoOffline();
      for (final id in [cowId, about]) {
        await worker.edit(
          id,
          (a) => a.copyWith(
            birthDate: CalendarDate(2023, 4, 2),
            birthApprox: false,
            motherTag: '0100',
          ),
        );
      }
      AnimalDraft found(CalendarDate born, {bool approx = false}) =>
          AnimalDraft(
            tag: 'x',
            species: Species.cattle,
            sex: Sex.female,
            birthDate: born,
            birthApprox: approx,
            motherTag: '0200',
            inzh: 'KZL112345678',
          );
      await owner.farm.animals.completeBatch({
        // The list has only the year.
        cowId: found(CalendarDate(2023, 7, 2), approx: true),
        about: found(CalendarDate(2023, 1, 1)),
      });
    },
    outcome: (cowId) async {
      final herd = await owner.farm.animals.watchHerd().first;
      expect(herd, hasLength(2));
      for (final cow in herd) {
        expect(
          (cow.birthDate, cow.birthApprox, cow.motherTag),
          (CalendarDate(2023, 4, 2), false, '0100'),
        );
        // Nobody has entered this.
        expect(cow.inzh, 'KZL112345678');
      }
    },
  );

  bothOffline(
    'a list has the calf of a cow for whom a person has set the next month',
    work: (cowId) async {
      await owner.farm.animals.setDueDate(cowId, CalendarDate(2026, 4, 1));
      await exchangeAndGoOffline();
      await worker.farm.animals.setDueDate(cowId, CalendarDate(2027, 5, 1));
      await owner.farm.animals.addBatch([
        AnimalDraft(
          tag: '0412/1',
          species: Species.cattle,
          sex: Sex.male,
          birthDate: CalendarDate(2026, 4, 3),
          motherTag: '0412',
        ),
      ]);
      expect((await owner.animal(cowId)).dueDate, isNull);
    },
    outcome: (cowId) async {
      for (final phone in [owner, worker]) {
        expect((await phone.animal(cowId)).dueDate, CalendarDate(2027, 5, 1));
      }
    },
  );

  bothOffline(
    'an animal is deleted here and changed there',
    work: (cowId) async {
      await worker.edit(cowId, (a) => a.copyWith(notes: 'до удаления'));
      await owner.farm.animals.delete(cowId);
      await worker.edit(cowId, (a) => a.copyWith(breed: 'после удаления'));
      await worker.weigh(cowId, 402);
    },
    outcome: (cowId) async {
      for (final phone in [owner, worker]) {
        expect(await phone.farm.animals.watchHerd().first, isEmpty);
        expect((await phone.animal(cowId)).deletedAt, isNotNull);
      }
    },
  );

  bothOffline(
    'one tag is given to two animals',
    work: (cowId) async {
      await owner.addCow('0500');
      await worker.addCow('0500');
    },
    outcome: (cowId) async {
      for (final phone in [owner, worker]) {
        final herd = await phone.farm.animals.watchHerd().first;
        expect(
          [
            for (final a in herd)
              if (a.tagConflict) a.tag,
          ],
          ['0500', '0500'],
        );
      }
      // One of them gets another tag, and the warning disappears.
      final wrong = (await worker.farm.animals.findByTag('0500'))!;
      await worker.edit(wrong.id, (a) => a.copyWith(tag: '0501'));
      await worker.online();
      await owner.online();
      for (final phone in [owner, worker]) {
        final herd = await phone.farm.animals.watchHerd().first;
        expect(
          herd.map((a) => a.tag),
          unorderedEquals(['0412', '0500', '0501']),
        );
        expect(herd.where((a) => a.tagConflict), isEmpty);
      }
    },
  );

  bothOffline(
    'an animal leaves the herd here and is changed there',
    work: (cowId) async {
      await owner.farm.animals.leave(
        cowId,
        date: CalendarDate(2026, 12, 25),
        reason: LeftReason.sold,
        salePrice: 450000,
        kg: 480,
      );
      await worker.edit(cowId, (a) => a.copyWith(notes: 'хромает'));
    },
    outcome: (cowId) async {
      for (final phone in [owner, worker]) {
        expect(await phone.farm.animals.watchHerd().first, isEmpty);
        final cow = (await phone.farm.animals.watchLeft().first).single;
        expect((cow.leftReason, cow.salePrice), (LeftReason.sold, 450000));
        expect(cow.lastWeighing!.kg, 480);
        expect((await phone.animal(cowId)).notes, 'хромает');
      }
    },
  );

  bothOffline(
    'an animal leaves the herd on different days for different reasons',
    work: (cowId) async {
      await owner.farm.animals.leave(
        cowId,
        date: CalendarDate(2026, 12, 25),
        reason: LeftReason.lost,
      );
      await worker.farm.animals.leave(
        cowId,
        date: CalendarDate(2026, 12, 24),
        reason: LeftReason.died,
      );
    },
    outcome: (cowId) async {
      final cow = await owner.animal(cowId);
      expect(cow.leftDate, CalendarDate(2026, 12, 24));
      expect(cow.leftReason, LeftReason.died);
    },
  );

  bothOffline(
    'an animal comes back here while its tag is given to another there',
    work: (cowId) async {
      await owner.farm.animals.leave(
        cowId,
        date: CalendarDate(2026, 12, 25),
        reason: LeftReason.lost,
      );
      await exchangeAndGoOffline();
      await owner.farm.animals.returnToHerd(cowId);
      await worker.addCow('0412');
    },
    outcome: (cowId) async {
      for (final phone in [owner, worker]) {
        final herd = await phone.farm.animals.watchHerd().first;
        expect(herd.map((a) => (a.tag, a.tagConflict)), [
          ('0412', true),
          ('0412', true),
        ]);
      }
    },
  );

  bothOffline(
    'an animal gets two new tags instead of a lost one',
    work: (cowId) async {
      await owner.farm.animals.setTag(cowId, '0998');
      await worker.farm.animals.setTag(cowId, '0999', inzh: 'KZL112345678');
    },
    outcome: (cowId) async {
      final cow = await owner.animal(cowId);
      expect((cow.tag, cow.inzh), ('0999', 'KZL112345678'));
      expect(cow.oldTags, ['0412']);
    },
  );

  bothOffline(
    'one weighing is deleted by both',
    work: (cowId) async {
      await owner.weigh(cowId, 400);
      await exchangeAndGoOffline();
      for (final phone in [owner, worker]) {
        final history = await phone.farm.weighings.watchHistory(cowId).first;
        await phone.farm.weighings.delete(history.single.id);
      }
    },
    outcome: (cowId) async =>
        expect(await owner.farm.weighings.watchHistory(cowId).first, isEmpty),
  );

  test('a change appears on the other phone by itself', () async {
    await owner.online();
    await worker.online();
    final cowId = await worker.addCow('0412', kg: 400);
    await worker.sentByItself();
    await owner.online();
    expect((await owner.animal(cowId)).tag, '0412');
    await expectSame();
  });

  test('nothing is doubled when the answers of the server are lost', () async {
    await owner.online();
    await worker.online();
    worker.network.losesAnswers = true;
    final cowId = await worker.addCow('0412', kg: 400);
    await worker.exchange();
    await worker.exchange();
    expect(worker.status, 'offline 2');
    worker.network.losesAnswers = false;
    await worker.online();
    await owner.online();
    expect((await owner.animal(cowId)).tag, '0412');
    expect(await owner.farm.weighings.watchHistory(cowId).first, hasLength(1));
    await expectSame();
  });

  test('a worker cannot delete an animal', () async {
    final cowId = await owner.addCow('0412');
    await owner.online();
    await worker.online();
    await worker.farm.animals.delete(cowId);
    await worker.exchange();
    final refused = (await worker.sync.watchFailed().first).single;
    expect(refused.error, 'forbidden');
    expect(worker.status, 'saved, failed 1');
    await owner.online();
    expect((await owner.animal(cowId)).deletedAt, isNull);
  });

  test('a person who is not in the farm keeps the records on the '
      'phone', () async {
    final stranger = await _Phone.start(workerClient);
    addTearDown(stranger.close);
    await stranger.addCow('0412', kg: 400);
    await stranger.pretendToBeInFarm();
    await stranger.exchange();
    expect(stranger.status, 'removed, failed 2');
    expect(await stranger.farm.animals.watchHerd().first, hasLength(1));
  });

  test('a phone that joins gets the whole farm, and the farm gets what was on '
      'the phone', () async {
    for (var i = 0; i < 2; i++) {
      await owner.farm.animals.addBatch([
        for (var n = 0; n < 300; n++) _cow('${i * 300 + n}'),
      ]);
    }
    await owner.online();
    final newcomer = await _Phone.start(workerClient);
    addTearDown(newcomer.close);
    await newcomer.addCow('9999', kg: 400);
    await newcomer.joinFarm((await owner.farm.farm.watch().first).joinCode!);
    await newcomer.online();
    expect(await newcomer.farm.animals.watchHerd().first, hasLength(601));
    await owner.online();
    expect(await newcomer.rows(), await owner.rows());
  });

  for (final seed in [1, 2, 3, 4]) {
    test('any work on both phones ends the same, example $seed', () async {
      final random = Random(seed);
      for (var step = 0; step < 60; step++) {
        final phone = random.nextBool() ? owner : worker;
        await phone.doSomething(random, mayDeleteAnimals: phone == owner);
        if (random.nextInt(6) == 0) {
          final other = random.nextBool() ? owner : worker;
          other.network.losesAnswers = random.nextInt(4) == 0;
          await other.exchange();
          other.network.losesAnswers = false;
        }
        if (random.nextInt(6) == 0) owner.goOffline();
        if (random.nextInt(6) == 0) worker.network.isOn = true;
      }
      await owner.online();
      await worker.online();
      await owner.online();
      await expectSame();

      final herd = await owner.farm.animals.watchHerd().first;
      expect(herd, isNotEmpty);
      final byTag = <String, int>{};
      for (final a in herd) {
        byTag.update(a.tag, (n) => n + 1, ifAbsent: () => 1);
      }
      for (final a in herd) {
        expect(a.tagConflict, byTag[a.tag]! > 1, reason: a.tag);
      }
      for (final a in await owner.farm.animals.watchLeft().first) {
        expect(a.tagConflict, isFalse, reason: a.tag);
      }
    });
  }
}

AnimalDraft _cow(String tag) =>
    AnimalDraft(tag: tag, species: Species.cattle, sex: Sex.female);

AnimalDraft _steer(String tag) => AnimalDraft(
  tag: tag,
  species: Species.cattle,
  sex: Sex.male,
  birthDate: CalendarDate(2025, 12, 1),
);

/// The app of one person without its screens.
class _Phone {
  _Phone._(this._client, this._db, this.farm);

  static Future<_Phone> start(
    SupabaseClient client, {
    DateTime Function() now = DateTime.now,
  }) async {
    final db = AppDatabase(NativeDatabase.memory());
    final farm = await LocalFarm.open(db, farmName: 'Ферма', now: now);
    return _Phone._(client, db, farm);
  }

  final SupabaseClient _client;
  final AppDatabase _db;
  final LocalFarm farm;
  late final network = _Network(CheckedSyncApi(_client));
  late final FarmSync sync = FarmSync(
    SyncStore(_db),
    network,
    wakeUps: const Stream.empty(),
  )..watchStatus().listen((value) => status = statusText(value));

  /// What the badge shows.
  String? status;

  Future<void> close() async {
    await sync.dispose();
    await _db.close();
  }

  // The next three do what the screen of the first start does.

  Future<Farm> createFarm() async {
    final registered = await AuthClient(_client)
        .createFarm(await farm.farm.watch().first);
    await _db.transaction(() async {
      await _db.update(_db.farms).replace(registered.toRow());
      await _belongTo(registered.id);
    });
    return registered;
  }

  Future<void> joinFarm(String code) async {
    final joined = (await AuthClient(_client).joinFarm(code))!;
    await _db.transaction(() async {
      final id = Value(joined.id);
      await _db.update(_db.farms).write(joined.toRow());
      await _db
          .update(_db.hayConfigs)
          .write(HayConfig(farmId: joined.id).toRow());
      await _db.update(_db.animals).write(AnimalsCompanion(farmId: id));
      await _db.update(_db.weighings).write(WeighingsCompanion(farmId: id));
      await _belongTo(joined.id);
    });
  }

  Future<void> pretendToBeInFarm() async =>
      _belongTo((await farm.farm.watch().first).id);

  Future<void> _belongTo(String farmId) => _db
      .update(_db.syncStates)
      .write(
        SyncStatesCompanion(
          farmId: Value(farmId),
          userId: Value(_client.auth.currentUser!.id),
          serverSeq: const Value(0),
        ),
      );

  void goOffline() => network.isOn = false;

  /// Turns the network on and exchanges everything.
  Future<void> online() async {
    network.isOn = true;
    await exchange();
    expect(status, 'saved');
  }

  Future<void> exchange() async {
    await sync.syncNow();
    // The badge follows the database with a short delay.
    await pumpEventQueue();
  }

  /// Waits until the phone has sent everything without being asked.
  Future<void> sentByItself() =>
      SyncStore(_db)
          .watchQueue()
          .firstWhere((queue) => queue.pending == 0)
          .timeout(const Duration(seconds: 10));

  Future<String> addCow(String tag, {double? kg}) => farm.animals.add(
    _cow(tag),
    firstWeighing: kg == null ? null : _today(kg),
  );

  Future<void> weigh(String cowId, double kg) =>
      farm.weighings.add(cowId, _today(kg));

  WeighingDraft _today(double kg) =>
      WeighingDraft(date: CalendarDate(2026, 12, 26), kg: kg);

  Future<Animal> animal(String id) =>
      (_db.select(_db.animals)..where((a) => a.id.equals(id))).getSingle();

  Future<HayPlan> hayPlanOn(CalendarDate day) async => hayPlan(
    await farm.hay.watch().first,
    herd: await farm.animals.watchHerd().first,
    left: await farm.animals.watchLeft().first,
    settings: (await farm.farm.watch().first).settings,
    today: day,
  );

  Future<void> edit(String id, Animal Function(Animal animal) change) async {
    final before = await animal(id);
    await farm.animals.edit(from: before, to: change(before));
  }

  /// One random thing that a person can do in the app.
  Future<void> doSomething(
    Random random, {
    required bool mayDeleteAnimals,
  }) async {
    final herd = await farm.animals.watchHerd().first;
    final left = await farm.animals.watchLeft().first;
    final tag = '${random.nextInt(30)}';
    final day = CalendarDate(2026, 12, 1 + random.nextInt(26));
    final hay = farm.hay;
    try {
      if (herd.isEmpty || random.nextInt(4) == 0) {
        await addCow(tag, kg: random.nextBool() ? 400 : null);
        return;
      }
      final id = herd[random.nextInt(herd.length)].id;
      switch (random.nextInt(15)) {
        case 0:
          await edit(id, (a) => a.copyWith(tag: tag));
        case 1:
          await edit(id, (a) => a.copyWith(notes: 'заметка $tag'));
        case 2:
          await edit(id, (a) => a.copyWith(breed: tag, sex: Sex.male));
        case 3:
          await weigh(id, 300 + random.nextInt(2000) / 10);
        case 4:
          final history = await farm.weighings.watchHistory(id).first;
          if (history.isNotEmpty) await farm.weighings.delete(history.first.id);
        case 5:
          await hay.setNorm(
            AnimalGroup.values[random.nextInt(AnimalGroup.values.length)],
            random.nextInt(200) / 10,
          );
        case 6:
          await hay.setStock(random.nextInt(2000) / 10);
        case 7:
          await farm.farm.saveSettings(
            FarmSettings(calfUntilMonths: 6 + random.nextInt(6)),
          );
        case 8:
          if (mayDeleteAnimals) await farm.animals.delete(id);
        case 9 || 10:
          await farm.animals.leave(
            id,
            date: day,
            reason: LeftReason.values[random.nextInt(LeftReason.values.length)],
            salePrice: random.nextInt(500000),
          );
        case 11:
          if (left.isNotEmpty) await farm.animals.returnToHerd(left.first.id);
        case 12:
          await farm.animals.setTag(id, tag);
        case 13:
          await farm.animals.setDueDate(id, random.nextBool() ? day : null);
        case 14:
          await hay.setFeedingFrom(random.nextBool() ? day : null);
          await hay.setDaysOnHay(random.nextInt(200));
          await hay.setBaleKg(200 + random.nextInt(100));
          await hay.setFrostPercent(random.nextInt(20));
      }
    } on TagTakenException {
      // The screen says so.
    }
  }

  /// All rows of the farm on this phone.
  Future<List<Object>> rows() async => [
    ...await _db.select(_db.farms).get(),
    ...await (_db.select(
      _db.farmMembers,
    )..orderBy([(m) => OrderingTerm.asc(m.userId)])).get(),
    ...await (_db.select(
      _db.animals,
    )..orderBy([(a) => OrderingTerm.asc(a.id)])).get(),
    ...await (_db.select(
      _db.weighings,
    )..orderBy([(w) => OrderingTerm.asc(w.id)])).get(),
    ...await _db.select(_db.hayConfigs).get(),
  ];

  /// The same rows on the server.
  Future<List<Object>> rowsOnServer() async {
    final farmId = (await farm.farm.watch().first).id;
    final animals = <Animal>[];
    final weighings = <Weighing>[];
    HayConfig? hay;
    PullResponse page;
    var since = 0;
    do {
      page = await network.pull(PullRequest(farmId: farmId, since: since));
      since = page.serverSeq;
      animals.addAll(page.animals);
      weighings.addAll(page.weighings);
      hay = page.hayConfig ?? hay;
    } while (page.hasMore);
    return [
      page.farm,
      ...page.members.toList()..sort((a, b) => a.userId.compareTo(b.userId)),
      ...animals..sort((a, b) => a.id.compareTo(b.id)),
      ...weighings..sort((a, b) => a.id.compareTo(b.id)),
      // The server has no row until somebody changes the hay.
      hay ?? HayConfig(farmId: farmId),
    ];
  }
}

/// The network of one phone.
class _Network implements SyncApi {
  _Network(this._server);

  final SyncApi _server;
  bool isOn = true;

  /// The server gets the changes, but the phone does not learn about it.
  bool losesAnswers = false;

  @override
  Future<PushResponse> push(PushRequest request) async {
    if (!isOn) throw const SocketException('No network');
    final response = await _server.push(request);
    if (losesAnswers) throw const SocketException('The connection broke');
    return response;
  }

  @override
  Future<PullResponse> pull(PullRequest request) async {
    if (!isOn) throw const SocketException('No network');
    return _server.pull(request);
  }
}
