import 'dart:async';

import 'package:app/data/local/local_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/sync/sync_store.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late AppDatabase db;
  late LocalFarm farm;
  late SyncStore store;
  late String farmId;

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() async {
    now = DateTime.utc(2026, 12, 25, 3);
    db = AppDatabase(NativeDatabase.memory());
    farm = await LocalFarm.open(
      db,
      farmName: 'Ферма',
      now: () => now = now.add(const Duration(seconds: 1)),
    );
    store = SyncStore(db, now: () => now);
    farmId = (await store.phone()).farmId;
    // The farm is registered on the server.
    await db
        .update(db.syncStates)
        .write(const SyncStatesCompanion(userId: Value('owner')));
  });
  tearDown(() => db.close());

  AnimalDraft cow(String tag) =>
      AnimalDraft(tag: tag, species: Species.cattle, sex: Sex.female);
  WeighingDraft kg(double kg) =>
      WeighingDraft(date: CalendarDate(2026, 12, 25), kg: kg);

  Future<List<Op>> ops() =>
      (db.select(db.ops)..orderBy([(o) => OrderingTerm.asc(o.seq)])).get();
  Future<Animal> animal(String id) =>
      (db.select(db.animals)..where((a) => a.id.equals(id))).getSingle();
  Future<void> change(String id, Animal Function(Animal animal) edit) async {
    final before = await animal(id);
    await farm.animals.edit(from: before, to: edit(before));
  }

  OpResult accepted(Op op) =>
      OpResult(opId: op.opId, outcome: OpOutcome.applied);
  OpResult refused(Op op, OpErrorCode error) =>
      OpResult(opId: op.opId, outcome: OpOutcome.rejected, error: error);

  /// Everything in the queue reaches the server.
  Future<void> sendAll() async {
    final sent = await store.nextBatch();
    await store.saveResults(sent, sent.map(accepted).toList());
  }

  /// An animal as the server has it, last changed by another phone.
  Animal serverCow(String id, {String tag = '0412'}) => Animal(
    id: id,
    farmId: farmId,
    tag: tag,
    species: Species.cattle,
    sex: Sex.female,
    fieldTs: {'tag': DateTime.utc(2026, 12, 25, 2)},
    updatedAt: DateTime.utc(2026, 12, 25, 2),
    updatedBy: 'worker',
  );
  Weighing serverWeighing(String id, String animalId, {double kg = 400}) =>
      Weighing(
        id: id,
        farmId: farmId,
        animalId: animalId,
        date: CalendarDate(2026, 12, 24),
        kg: kg,
        source: WeighingSource.scale,
        createdAt: DateTime.utc(2026, 12, 24, 5),
        createdBy: 'worker',
      );
  Photo serverPhoto(String id, String animalId) => Photo(
    id: id,
    farmId: farmId,
    animalId: animalId,
    storagePath: '$farmId/$animalId/$id.jpg',
    takenAt: DateTime.utc(2026, 12, 24, 5),
    kind: PhotoKind.side,
    width: 1600,
    height: 1200,
  );
  FarmMember member(String userId, MemberRole role) => FarmMember(
    farmId: farmId,
    userId: userId,
    role: role,
    createdAt: DateTime.utc(2026, 12, 24),
  );
  Future<PullResponse> page({
    int serverSeq = 1,
    bool hasMore = false,
    Farm? farmRow,
    List<FarmMember> members = const [],
    List<Animal> animals = const [],
    List<Weighing> weighings = const [],
    List<Photo> photos = const [],
    HayConfig? hayConfig,
  }) async => PullResponse(
    serverSeq: serverSeq,
    hasMore: hasMore,
    farm: farmRow ?? await db.select(db.farms).getSingle(),
    members: members,
    animals: animals,
    weighings: weighings,
    photos: photos,
    hayConfig: hayConfig,
  );
  Future<bool> save(PullResponse page) async =>
      store.savePage(await store.phone(), page);

  group('queue', () {
    test('counts the changes that wait and the refused ones', () async {
      final counts = StreamIterator(
        store.watchQueue().map((q) => (q.pending, q.failed)),
      );
      Future<(int, int)> next() async {
        await counts.moveNext();
        return counts.current;
      }

      expect(await next(), (0, 0));
      await farm.animals.addBatch([cow('1'), cow('2'), cow('3')]);
      expect(await next(), (3, 0));
      final sent = await store.nextBatch();
      await store.saveResults(sent, [
        accepted(sent[0]),
        refused(sent[1], OpErrorCode.invalid),
        accepted(sent[2]),
      ]);
      expect(await next(), (0, 1));
      await counts.cancel();
    });

    test('says whose phone it is', () async {
      expect((await store.watchQueue().first).userId, 'owner');
      expect((await store.watchQueue().first).farmId, farmId);
    });

    test('goes in the order of the changes, 200 at a time', () async {
      await farm.animals.addBatch([for (var i = 0; i < 250; i++) cow('$i')]);
      final first = await store.nextBatch();
      expect(first.map((op) => op.patch['tag']), [
        for (var i = 0; i < 200; i++) '$i',
      ]);
      await store.saveResults(first, first.map(accepted).toList());
      final second = await store.nextBatch();
      expect(second.map((op) => op.patch['tag']), [
        for (var i = 200; i < 250; i++) '$i',
      ]);
    });

    test('drawings go in small parts, or a slow network never takes '
        'them', () async {
      final id = await farm.animals.add(cow('0412'));
      for (var i = 0; i < 10; i++) {
        await change(id, (a) => a.copyWith(avatar: '$i' * 28000));
      }
      var parts = 0;
      while (true) {
        final part = await store.nextBatch();
        if (part.isEmpty) break;
        expect(PushRequest(farmId: farmId, ops: part).size, lessThan(120000));
        await store.saveResults(part, part.map(accepted).toList());
        parts++;
      }
      expect(parts, 4);
    });

    test('one change goes even when it is larger than a part', () async {
      final id = await farm.animals.add(cow('0412'));
      await sendAll();
      await change(id, (a) => a.copyWith(notes: 'x' * 200000));
      expect(await store.nextBatch(), hasLength(1));
    });

    test('forgets accepted changes and keeps refused ones', () async {
      await farm.animals.addBatch([cow('1'), cow('2'), cow('3')]);
      final sent = await store.nextBatch();
      await store.saveResults(sent, [
        accepted(sent[0]),
        refused(sent[1], OpErrorCode.notFound),
        OpResult(opId: sent[2].opId, outcome: OpOutcome.duplicate),
      ]);
      expect(await store.nextBatch(), isEmpty);
      final failed = (await store.watchFailed().first).single;
      expect(failed.patch['tag'], '2');
      expect(failed.status, OpStatus.failed);
      expect(failed.error, 'not_found');
    });

    test('an answer without a result for a change changes nothing', () async {
      await farm.animals.addBatch([cow('1'), cow('2')]);
      final sent = await store.nextBatch();
      await expectLater(
        store.saveResults(sent, [accepted(sent[0])]),
        throwsFormatException,
      );
      expect(await store.nextBatch(), sent);
    });

    test('refused changes go again in their old order', () async {
      await farm.animals.addBatch([cow('1'), cow('2')]);
      final sent = await store.nextBatch();
      await store.saveResults(sent, [
        refused(sent[0], OpErrorCode.invalid),
        refused(sent[1], OpErrorCode.invalid),
      ]);
      await farm.animals.add(cow('3'));
      await store.queueFailedAgain();
      final again = await store.nextBatch();
      expect(again.map((op) => op.patch['tag']), ['1', '2', '3']);
      expect(again.map((op) => op.opId).take(2), sent.map((op) => op.opId));
      expect(again.map((op) => op.error), everyElement(isNull));
    });

    test('a person who left the farm sees everything as not saved', () async {
      await farm.animals.addBatch([for (var i = 0; i < 250; i++) cow('$i')]);
      expect(await store.refuseAll(await store.phone()), isTrue);
      expect(await store.nextBatch(), isEmpty);
      final failed = await store.watchFailed().first;
      expect(failed, hasLength(250));
      expect(failed.map((op) => op.error).toSet(), {'forbidden'});
    });

    test('a refusal from the old farm does not touch the queue for the new '
        'one', () async {
      final asked = await store.phone();
      await farm.animals.add(cow('0412'));
      await db
          .update(db.syncStates)
          .write(const SyncStatesCompanion(farmId: Value('new farm')));
      expect(await store.refuseAll(asked), isFalse);
      expect(await store.nextBatch(), hasLength(1));
    });
  });

  group('rows of the server', () {
    test('appear on this phone', () async {
      final hay = HayConfig(farmId: farmId, daysOnHay: 200, stockT: 120);
      final farmRow = (await db.select(db.farms).getSingle()).copyWith(
        name: 'Ақжол',
        joinCode: 'TEST22',
      );
      final members = [
        member('owner', MemberRole.owner),
        member('worker', MemberRole.worker),
      ];
      expect(
        await save(
          await page(
            farmRow: farmRow,
            members: members,
            animals: [serverCow('a')],
            weighings: [serverWeighing('w', 'a')],
            photos: [serverPhoto('p', 'a')],
            hayConfig: hay,
          ),
        ),
        isTrue,
      );
      expect(await farm.farm.watch().first, farmRow);
      expect(await farm.farm.watchMembers().first, unorderedEquals(members));
      expect(await animal('a'), serverCow('a'));
      expect(await farm.weighings.watchHistory('a').first, [
        serverWeighing('w', 'a'),
      ]);
      expect(await db.select(db.photos).get(), [serverPhoto('p', 'a')]);
      expect(await farm.hay.watch().first, hay);
    });

    test('replace what the phone had', () async {
      final id = await farm.animals.add(cow('0412'), firstWeighing: kg(400));
      await sendAll();
      final weighing = (await farm.weighings.watchHistory(id).first).single;
      final deleted = weighing.copyWith(
        deletedAt: DateTime.utc(2026, 12, 25, 4),
      );
      await save(
        await page(
          animals: [serverCow(id, tag: '0413')],
          weighings: [deleted],
        ),
      );
      expect(await animal(id), serverCow(id, tag: '0413'));
      expect(await farm.weighings.watchHistory(id).first, isEmpty);
    });

    test('a weighing can come before its animal', () async {
      await save(await page(weighings: [serverWeighing('w', 'a')]));
      await save(await page(serverSeq: 2, animals: [serverCow('a')]));
      final herd = await farm.animals.watchHerd().first;
      expect(herd.single.lastWeighing?.kg, 400);
    });

    test('people who left the farm disappear', () async {
      final owner = member('owner', MemberRole.owner);
      await save(
        await page(members: [owner, member('worker', MemberRole.worker)]),
      );
      await save(await page(serverSeq: 2, members: [owner]));
      expect(await farm.farm.watchMembers().first, [owner]);
    });

    test('a photo keeps its file on this phone', () async {
      final photo = serverPhoto('p', 'a').copyWith(storagePath: null);
      await db
          .into(db.photos)
          .insert(
            PhotosCompanion.insert(
              id: photo.id,
              farmId: photo.farmId,
              animalId: photo.animalId,
              takenAt: photo.takenAt,
              kind: photo.kind,
              width: photo.width,
              height: photo.height,
              localPath: const Value('photos/p.jpg'),
            ),
          );
      await save(await page(photos: [serverPhoto('p', 'a')]));
      expect(
        await db.select(db.photos).getSingle(),
        serverPhoto('p', 'a').copyWith(localPath: 'photos/p.jpg'),
      );
    });

    test('do not wake the screens when nothing is new', () async {
      final members = [member('owner', MemberRole.owner)];
      await save(await page(members: members));
      final events = <Object>[];
      final watching = [
        farm.farm.watch().listen(events.add),
        farm.farm.watchMembers().listen(events.add),
        farm.hay.watch().listen(events.add),
        farm.animals.watchHerd().listen(events.add),
      ];
      await pumpEventQueue();
      expect(events, hasLength(4));
      await save(await page(serverSeq: 2, members: members));
      await pumpEventQueue();
      expect(events, hasLength(4));
      await Future.wait([for (final w in watching) w.cancel()]);
    });

    test('the next request goes on from the last page', () async {
      await save(await page(serverSeq: 200, hasMore: true));
      expect((await store.phone()).serverSeq, 200);
      expect((await store.phone()).lastSyncAt, isNull);
      await save(await page(serverSeq: 321));
      expect((await store.phone()).serverSeq, 321);
      expect((await store.phone()).lastSyncAt, now);
    });

    for (final (what, changed) in [
      ('farm', const SyncStatesCompanion(farmId: Value('new farm'))),
      ('account', const SyncStatesCompanion(userId: Value('new user'))),
      ('place to go on from', const SyncStatesCompanion(serverSeq: Value(7))),
    ]) {
      test('are dropped when the $what changed during the request', () async {
        final asked = await store.phone();
        final answer = await page(animals: [serverCow('a')]);
        await db.update(db.syncStates).write(changed);
        final before = await store.phone();
        expect(await store.savePage(asked, answer), isFalse);
        expect(await db.select(db.animals).get(), isEmpty);
        expect(await store.phone(), before);
      });
    }
  });

  group('changes that are not sent yet', () {
    test('stay in their fields, the rest comes from the server', () async {
      final id = await farm.animals.add(cow('0412'));
      await sendAll();
      await change(id, (a) => a.copyWith(breed: 'ангус', notes: 'хромает'));
      await save(
        await page(
          animals: [
            serverCow(id, tag: '0413').copyWith(
              breed: 'герефорд',
              motherTag: '0100',
              notes: 'от сервера',
            ),
          ],
        ),
      );
      final merged = await animal(id);
      expect(merged.breed, 'ангус');
      expect(merged.notes, 'хромает');
      expect(merged.tag, '0413');
      expect(merged.motherTag, '0100');
    });

    test('stay also after the server refused them', () async {
      final id = await farm.animals.add(cow('0412'));
      await sendAll();
      await change(id, (a) => a.copyWith(notes: 'хромает'));
      final sent = await store.nextBatch();
      await store.saveResults(sent, [
        refused(sent.single, OpErrorCode.invalid),
      ]);
      await save(await page(animals: [serverCow(id)]));
      expect((await animal(id)).notes, 'хромает');
    });

    test('the last of several changes of a field stays', () async {
      final id = await farm.animals.add(cow('0412'));
      await sendAll();
      await change(id, (a) => a.copyWith(notes: 'первая'));
      await change(id, (a) => a.copyWith(notes: 'вторая'));
      await save(await page(animals: [serverCow(id)]));
      expect((await animal(id)).notes, 'вторая');
    });

    test('an animal and a weighing deleted here stay deleted', () async {
      final id = await farm.animals.add(cow('0412'), firstWeighing: kg(400));
      final weighing = (await farm.weighings.watchHistory(id).first).single;
      await sendAll();
      await farm.weighings.delete(weighing.id);
      await farm.animals.delete(id);
      await save(await page(animals: [serverCow(id)], weighings: [weighing]));
      expect((await animal(id)).deletedAt, isNotNull);
      expect(await farm.weighings.watchHistory(id).first, isEmpty);
    });

    test('a norm changed here does not hide a norm changed there', () async {
      final today = CalendarDate.onFarm(now);
      final yesterday = today.addDays(-1);
      await farm.hay.setNorm(AnimalGroup.cow, 12);
      await farm.hay.setFrostPercent(20);
      await farm.hay.setFeedingFrom(today);
      await save(
        await page(
          hayConfig: HayConfig(
            farmId: farmId,
            stockT: 90,
            winters: {CalendarDate(2025, 11, 1): 170},
            frost: {yesterday: 10, today: 30},
            norms: HayNorms(
              changes: {
                AnimalGroup.cow: {yesterday: 11, today: 13},
                AnimalGroup.sheep: {yesterday: 2},
              },
            ),
          ),
        ),
      );
      final hay = await farm.hay.watch().first;
      expect(hay.norms.changes, {
        AnimalGroup.cow: {yesterday: 11, today: 12},
        AnimalGroup.sheep: {yesterday: 2},
      });
      expect(hay.frost, {yesterday: 10, today: 20});
      expect(hay.winters, {CalendarDate(2025, 11, 1): 170, today: 180});
      expect(hay.stockT, 90);
    });

    test('the same for the name and the ages of the farm', () async {
      await farm.farm.rename('Своя');
      await farm.farm.saveSettings(const FarmSettings(calfUntilMonths: 10));
      final farmRow = (await farm.farm.watch().first).copyWith(
        name: 'Чужая',
        region: 'Другой район',
        settings: const FarmSettings(steerUntilMonths: 20),
      );
      await save(await page(farmRow: farmRow));
      final saved = await farm.farm.watch().first;
      expect(saved.name, 'Своя');
      expect(saved.region, 'Другой район');
      expect(
        saved.settings,
        const FarmSettings(calfUntilMonths: 10, steerUntilMonths: 20),
      );
    });

    test('a new change is later than both values it replaces', () async {
      final id = await farm.animals.add(cow('0412'));
      await sendAll();
      await change(id, (a) => a.copyWith(breed: 'ангус', notes: 'моя'));
      // The other phone has changed one field before and one after.
      final before = now.subtract(const Duration(hours: 1));
      final after = now.add(const Duration(hours: 1));
      await save(
        await page(
          animals: [
            serverCow(id).copyWith(
              breed: 'герефорд',
              notes: 'чужая',
              fieldTs: {'breed': before, 'notes': after},
            ),
          ],
        ),
      );
      final ownTime = (await ops()).single.clientTs;
      now = now.subtract(const Duration(days: 1)); // The clock was corrected.
      await change(id, (a) => a.copyWith(breed: 'местная'));
      expect((await ops()).last.clientTs.isAfter(ownTime), isTrue);
      await change(id, (a) => a.copyWith(notes: 'новая'));
      expect((await ops()).last.clientTs.isAfter(after), isTrue);
    });

    test('the same for a norm', () async {
      await farm.hay.setNorm(AnimalGroup.cow, 12);
      final ownTime = (await ops()).single.clientTs;
      final before = ownTime.subtract(const Duration(hours: 1));
      await save(
        await page(
          hayConfig: HayConfig(
            farmId: farmId,
            fieldTs: {'norms.cow@${CalendarDate.onFarm(now)}': before},
          ),
        ),
      );
      now = now.subtract(const Duration(days: 1)); // The clock was corrected.
      await farm.hay.setNorm(AnimalGroup.cow, 13);
      expect((await ops()).last.clientTs.isAfter(ownTime), isTrue);
    });

    test(
      'a norm changed again is later than the one from the server',
      () async {
        final today = CalendarDate.onFarm(now);
        final after = now.add(const Duration(hours: 1));
        await save(
          await page(
            hayConfig: HayConfig(
              farmId: farmId,
              norms: HayNorms(
                changes: {
                  AnimalGroup.cow: {today: 11},
                },
              ),
              fieldTs: {'norms.cow@$today': after},
            ),
          ),
        );
        await farm.hay.setNorm(AnimalGroup.cow, 12);
        expect((await ops()).single.clientTs.isAfter(after), isTrue);
      },
    );
  });
}

extension on PushRequest {
  int get size => toJson().toString().length;
}
