@Tags(['server'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:app/domain/models/models.dart';
import 'package:app/sync/sync_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import 'local_server.dart';

/// A phone that sends the operations it is told to.
class _Phone {
  _Phone(this.api, this.farmId, {String? deviceId})
    : deviceId = deviceId ?? newId();

  final CheckedSyncApi api;
  final String farmId;
  final String deviceId;
  int since = 0;

  Op op(
    OpEntity entity,
    String entityId,
    Map<String, dynamic> patch, {
    DateTime? at,
  }) => Op(
    opId: newId(),
    entity: entity,
    entityId: entityId,
    patch: patch,
    clientTs: at ?? _minutes(0),
    deviceId: deviceId,
  );

  Op edit(String animalId, Map<String, dynamic> patch, {DateTime? at}) =>
      op(OpEntity.animals, animalId, patch, at: at);

  Future<List<OpResult>> push(List<Op> ops) async =>
      (await api.push(PushRequest(farmId: farmId, ops: ops))).results;

  /// Sends [ops] that do not follow the contract.
  Future<List<OpResult>> pushWrong(List<Op> ops) async =>
      (await api.unchecked.push(PushRequest(farmId: farmId, ops: ops))).results;

  /// Sends [ops], which the server must accept.
  Future<void> send(List<Op> ops) async {
    for (final result in await push(ops)) {
      expect(result.outcome, OpOutcome.applied, reason: '$result');
    }
  }

  Future<PullResponse> pullAll() async =>
      api.pull(PullRequest(farmId: farmId, since: 0));

  Future<Animal> animal(String id) async =>
      (await pullAll()).animals.singleWhere((a) => a.id == id);
}

/// A moment in the past, so that the clock of the server is not involved.
DateTime _minutes(int minutes) =>
    DateTime.utc(2026, 12, 1, 5).add(Duration(minutes: minutes));

const _cow = {'tag': '0412', 'species': 'cattle', 'sex': 'f'};

Map<String, dynamic> _weight(String animalId, num kg) => {
  'animal_id': animalId,
  'date': '2026-12-01',
  'kg': kg,
  'source': 'scale',
  'created_at': '2026-12-01T05:00:00.000Z',
};

Map<String, dynamic> _deletion(int minutes) => {
  'deleted_at': _minutes(minutes).toIso8601String(),
};

/// For checks that must not depend on who is first to reach the server.
void _inBothOrders(
  String description,
  Future<void> Function(Future<void> Function(List<Future<void> Function()>))
  body,
) {
  test('$description, in one order', () async {
    await body((actions) async {
      for (final action in actions) {
        await action();
      }
    });
  });
  test('$description, in the other order', () async {
    await body((actions) async {
      for (final action in actions.reversed) {
        await action();
      }
    });
  });
}

void main() {
  late SupabaseClient ownerClient;
  late SupabaseClient workerClient;
  setUpAll(() async {
    ownerClient = await signInAsOwner();
    workerClient = await signInAsWorker();
  });
  tearDownAll(() async {
    await ownerClient.dispose();
    await workerClient.dispose();
  });

  late Farm farm;
  late _Phone owner;
  late _Phone worker;
  setUp(() async {
    farm = await createFarm(ownerClient, worker: workerClient);
    owner = _Phone(CheckedSyncApi(ownerClient), farm.id);
    worker = _Phone(CheckedSyncApi(workerClient), farm.id);
  });

  /// An animal that both phones know.
  Future<String> addCow([Map<String, dynamic> more = const {}]) async {
    final id = newId();
    await owner.send([
      owner.edit(id, {..._cow, ...more}),
    ]);
    return id;
  }

  group('push', () {
    test('the example request of the contract', () async {
      // Every id of the example gets a new beginning, so that the test can run
      // again on the same database.
      const example = '0193f0a0-0000-7000-8000-0000';
      final own = '${newId().substring(0, 24)}0000';
      final json = File('../contracts/fixtures/push_request.json')
          .readAsStringSync()
          .replaceAll('${example}00000001', farm.id)
          .replaceAll(example, own);
      final request = PushRequest.fromJson(
        jsonDecode(json) as Map<String, dynamic>,
      );
      final results = await owner.push(request.ops);
      expect(results.map((r) => r.error?.code ?? r.outcome.code), [
        'applied',
        'applied',
        'applied',
        'applied',
        'not_found',
        'applied',
        'applied',
        'applied',
        'applied',
        'applied',
        'not_found',
      ]);

      final page = await worker.pullAll();
      final cow = page.animals.singleWhere((a) => a.sex == Sex.female);
      expect((cow.tag, cow.tagTemp), ('0999', false));
      expect(cow.oldTags, ['0412']);
      expect(cow.birthDate, CalendarDate(2021, 10, 25));
      expect(cow.birthApprox, isTrue);
      expect(cow.notes, 'Хромает, показать ветеринару');
      expect(cow.photoId, page.photos.single.id);
      expect(cow.fieldTs['sex'], DateTime.utc(2026, 12, 25, 3, 10));
      expect(cow.fieldTs['notes'], DateTime.utc(2026, 12, 25, 3, 14));
      expect(cow.updatedBy, ownerClient.auth.currentUser!.id);
      final calf = page.animals.singleWhere((a) => a.sex == Sex.male);
      expect((calf.tag, calf.tagTemp), ('0517', false));
      expect(calf.oldTags, isEmpty);
      expect((calf.sireTag, calf.sireNo), ('Батыр', '398000123'));
      expect(calf.inzh, 'KZL112345678');
      expect(calf.registeredDate, CalendarDate(2026, 12, 25));
      final weighing = page.weighings.single;
      expect(weighing.toJson(), {
        ...request.ops[1].patch,
        'id': weighing.id,
        'farm_id': farm.id,
        'deleted_at': null,
        'created_by': ownerClient.auth.currentUser!.id,
      });
      expect(page.photos.single.width, 1600);
      expect(
        page.hayConfig!.copyWith(fieldTs: {}),
        HayConfig(
          farmId: farm.id,
          stockT: 900.25,
          stockDate: CalendarDate(2026, 12, 25),
          winters: {
            CalendarDate(2026, 11, 1): 0,
            CalendarDate(2026, 11, 15): 180,
          },
          baleKg: 250,
          frost: {CalendarDate(2026, 12, 25): 10},
          norms: HayNorms(
            changes: {
              AnimalGroup.sheep: {CalendarDate(2026, 12, 25): 1.8},
            },
          ),
        ),
      );
      expect(page.farm.settings, const FarmSettings(heiferUntilMonths: 28));
    });

    test('a repeated request changes nothing', () async {
      final id = newId();
      final ops = [
        owner.edit(id, _cow),
        owner.op(OpEntity.weighings, newId(), _weight(id, 400)),
      ];
      await owner.send(ops);
      await owner.send([
        owner.edit(id, {'tag': '0413'}, at: _minutes(1)),
      ]);
      final before = await owner.pullAll();
      final results = await owner.push(ops);
      expect(results.map((r) => r.outcome), [
        OpOutcome.duplicate,
        OpOutcome.duplicate,
      ]);
      expect(await owner.pullAll(), before);
    });

    test('the same operation twice in one request', () async {
      final op = owner.edit(newId(), _cow);
      final results = await owner.push([op, op]);
      expect(results.map((r) => r.outcome), [
        OpOutcome.applied,
        OpOutcome.duplicate,
      ]);
    });

    test('a refused operation does not stop the others', () async {
      final id = newId();
      final results = await owner.push([
        owner.edit(newId(), {'notes': 'No such animal'}),
        owner.edit(id, _cow),
        owner.op(OpEntity.weighings, newId(), _weight(newId(), 400)),
        owner.op(OpEntity.weighings, newId(), _weight(id, 400)),
      ]);
      expect(results.map((r) => r.error), [
        OpErrorCode.notFound,
        null,
        OpErrorCode.notFound,
        null,
      ]);
      final page = await owner.pullAll();
      expect(page.animals.single.id, id);
      expect(page.weighings.single.animalId, id);
    });

    test('an operation that only the database refuses', () async {
      // The id of the operation is taken in another farm. The server finds it
      // out only when it saves the changes.
      final op = owner.edit(newId(), _cow);
      await owner.send([op]);
      final other = await createFarm(ownerClient);
      final phone = _Phone(owner.api, other.id);
      final good = [
        for (var i = 0; i < 4; i++) phone.edit(newId(), {..._cow, 'tag': '$i'}),
      ];
      final results = await phone.push([
        ...good.take(2),
        op.copyWith(entityId: newId()),
        ...good.skip(2),
      ]);
      expect(results.map((r) => r.error), [
        null,
        null,
        OpErrorCode.invalid,
        null,
        null,
      ]);
      expect((await phone.pullAll()).animals, hasLength(4));
    });
  });

  group('two phones change one animal', () {
    _inBothOrders('the later value of a field wins', (inOrder) async {
      final id = await addCow();
      await inOrder([
        () => owner.send([
          owner.edit(id, {'notes': 'earlier', 'breed': 'x'}, at: _minutes(1)),
        ]),
        () => worker.send([
          worker.edit(id, {'notes': 'later'}, at: _minutes(2)),
        ]),
      ]);
      final animal = await owner.animal(id);
      expect(animal.notes, 'later');
      expect(animal.breed, 'x');
      expect(animal.fieldTs['notes'], _minutes(2));
      expect(animal.fieldTs['breed'], _minutes(1));
    });

    _inBothOrders('an emptied field is a value too', (inOrder) async {
      final id = await addCow({'notes': 'old'});
      await inOrder([
        () => owner.send([
          owner.edit(id, {'notes': 'new'}, at: _minutes(1)),
        ]),
        () => worker.send([
          worker.edit(id, {'notes': null}, at: _minutes(2)),
        ]),
      ]);
      expect((await owner.animal(id)).notes, isNull);
    });

    _inBothOrders('at the same time the larger device wins', (inOrder) async {
      final id = await addCow();
      final ids = [newId(), newId()]..sort();
      final smaller = _Phone(owner.api, farm.id, deviceId: ids.first);
      final larger = _Phone(worker.api, farm.id, deviceId: ids.last);
      await inOrder([
        () => smaller.send([
          smaller.edit(id, {'notes': 'smaller'}, at: _minutes(1)),
        ]),
        () => larger.send([
          larger.edit(id, {'notes': 'larger'}, at: _minutes(1)),
        ]),
      ]);
      expect((await owner.animal(id)).notes, 'larger');
    });

    test('one phone changes a field twice in the same moment', () async {
      final id = await addCow();
      await owner.send([
        owner.edit(id, {'notes': 'first'}, at: _minutes(1)),
        owner.edit(id, {'notes': 'second'}, at: _minutes(1)),
      ]);
      await owner.send([
        owner.edit(id, {'notes': 'third'}, at: _minutes(1)),
      ]);
      expect((await owner.animal(id)).notes, 'third');
    });

    _inBothOrders('an edit does not bring back a deleted animal', (
      inOrder,
    ) async {
      final id = await addCow();
      await inOrder([
        () => owner.send([owner.edit(id, _deletion(1), at: _minutes(1))]),
        () => worker.send([
          worker.edit(id, {'notes': 'later'}, at: _minutes(2)),
        ]),
      ]);
      final animal = await owner.animal(id);
      expect(animal.deletedAt, _minutes(1));
      expect(animal.notes, 'later');
    });

    _inBothOrders('the day and the reason of leaving stay together', (
      inOrder,
    ) async {
      final id = await addCow();
      await inOrder([
        () => owner.send([
          owner.edit(id, const {
            'left_date': '2026-12-02',
            'left_reason': 'sold',
            'sale_price': 450000,
          }, at: _minutes(1)),
        ]),
        () => worker.send([
          worker.edit(id, const {
            'left_date': '2026-12-01',
            'left_reason': 'died',
          }, at: _minutes(2)),
        ]),
      ]);
      final animal = await owner.animal(id);
      expect(animal.leftDate, CalendarDate(2026, 12, 1));
      expect(animal.leftReason, LeftReason.died);
      expect(animal.salePrice, 450000);
    });

    test('a phone whose clock is ahead does not always win', () async {
      final id = await addCow();
      final now = DateTime.now().toUtc();
      await owner.send([
        owner.edit(id, {
          'notes': 'wrong clock',
        }, at: now.add(const Duration(hours: 1))),
      ]);
      final stored = (await owner.animal(id)).fieldTs['notes']!;
      expect(stored.difference(now).inMinutes.abs(), lessThan(5));
      await worker.send([
        worker.edit(id, {
          'notes': 'right clock',
        }, at: stored.add(const Duration(seconds: 1))),
      ]);
      expect((await owner.animal(id)).notes, 'right clock');
    });

    test('a few minutes ahead are fine', () async {
      final id = await addCow();
      final soon = DateTime.now().toUtc().add(const Duration(minutes: 3));
      final at = DateTime.fromMillisecondsSinceEpoch(
        soon.millisecondsSinceEpoch,
        isUtc: true,
      );
      await owner.send([
        owner.edit(id, {'notes': 'x'}, at: at),
      ]);
      expect((await owner.animal(id)).fieldTs['notes'], at);
    });

    test('a change that lost still brings the winner to its phone', () async {
      final id = await addCow();
      await worker.send([
        worker.edit(id, {'notes': 'later'}, at: _minutes(2)),
      ]);
      final seen = (await owner.pullAll()).serverSeq;
      await owner.send([
        owner.edit(id, {'notes': 'earlier'}, at: _minutes(1)),
      ]);
      final page = await owner.api.pull(
        PullRequest(farmId: farm.id, since: seen),
      );
      expect(page.animals.single.notes, 'later');
    });
  });

  group('the farm and hay', () {
    _inBothOrders('norms of different groups do not collide', (inOrder) async {
      await inOrder([
        () => owner.send([
          owner.op(OpEntity.hayConfig, farm.id, const {
            'norms': {'cow': 11, 'bull': 17},
          }, at: _minutes(1)),
        ]),
        () => worker.send([
          worker.op(OpEntity.hayConfig, farm.id, const {
            'days_on_hay': 190,
            'norms': {'sheep': 2, 'bull': 18},
          }, at: _minutes(2)),
        ]),
      ]);
      final hay = (await owner.pullAll()).hayConfig!;
      expect(hay.norms, const HayNorms(cow: 11, bull: 18, sheep: 2));
      expect(hay.daysOnHay, 190);
      expect(hay.stockT, 0);
      expect(hay.fieldTs, {
        'norms.cow': _minutes(1),
        'norms.bull': _minutes(2),
        'norms.sheep': _minutes(2),
        'days_on_hay': _minutes(2),
      });
    });

    _inBothOrders('norms, frost and winters of different days do not collide', (
      inOrder,
    ) async {
      await inOrder([
        () => owner.send([
          owner.op(OpEntity.hayConfig, farm.id, const {
            'norms': {'cow@2026-12-01': 11, 'cow@2026-12-05': 12},
            'frost': {'2026-12-01': 10, '2026-12-05': 20},
            'winters': {'2026-11-01': 180},
          }, at: _minutes(1)),
        ]),
        () => worker.send([
          worker.op(OpEntity.hayConfig, farm.id, const {
            'norms': {'cow@2026-12-05': 13},
            'frost': {'2026-12-05': 0},
            'winters': {'2026-11-01': 0, '2026-11-15': 150},
          }, at: _minutes(2)),
        ]),
      ]);
      final hay = (await owner.pullAll()).hayConfig!;
      final first = CalendarDate(2026, 12, 1);
      final fifth = CalendarDate(2026, 12, 5);
      expect(hay.norms.changes, {
        AnimalGroup.cow: {first: 11, fifth: 13},
      });
      expect(hay.frost, {first: 10, fifth: 0});
      expect(hay.winters, {
        CalendarDate(2026, 11, 1): 0,
        CalendarDate(2026, 11, 15): 150,
      });
      expect(hay.fieldTs, {
        'norms.cow@2026-12-01': _minutes(1),
        'norms.cow@2026-12-05': _minutes(2),
        'frost.2026-12-01': _minutes(1),
        'frost.2026-12-05': _minutes(2),
        'winters.2026-11-01': _minutes(2),
        'winters.2026-11-15': _minutes(2),
      });
    });

    _inBothOrders('at the same time the larger device sets the norm', (
      inOrder,
    ) async {
      final ids = [newId(), newId()]..sort();
      final smaller = _Phone(owner.api, farm.id, deviceId: ids.first);
      final larger = _Phone(worker.api, farm.id, deviceId: ids.last);
      Op cow(_Phone phone, num norm) => phone.op(OpEntity.hayConfig, farm.id, {
        'norms': {'cow': norm},
      }, at: _minutes(1));
      await inOrder([
        () => smaller.send([cow(smaller, 11)]),
        () => larger.send([cow(larger, 12)]),
      ]);
      expect((await owner.pullAll()).hayConfig!.norms.cow, 12);
    });

    _inBothOrders('the name and the limits of groups', (inOrder) async {
      await inOrder([
        () => owner.send([
          owner.op(OpEntity.farms, farm.id, const {
            'name': 'Earlier',
            'settings': {'calf_until_months': 10},
          }, at: _minutes(1)),
        ]),
        () => worker.send([
          worker.op(OpEntity.farms, farm.id, const {
            'name': 'Later',
            'settings': {'steer_until_months': 20},
          }, at: _minutes(2)),
        ]),
      ]);
      final saved = (await owner.pullAll()).farm;
      expect(saved.name, 'Later');
      expect(
        saved.settings,
        const FarmSettings(calfUntilMonths: 10, steerUntilMonths: 20),
      );
      expect(saved.region, Farm.defaultRegion);
    });

    test('only the farm of the request changes', () async {
      final other = await createFarm(ownerClient);
      final results = await owner.push([
        owner.op(OpEntity.farms, other.id, const {'name': 'x'}),
        owner.op(OpEntity.hayConfig, other.id, const {'stock_t': 1}),
      ]);
      expect(results.map((r) => r.error), [
        OpErrorCode.invalid,
        OpErrorCode.invalid,
      ]);
      expect((await _Phone(owner.api, other.id).pullAll()).farm.name, 'Ферма');
    });
  });

  group('weighings and photos', () {
    late String cow;
    late String id;
    setUp(() async {
      cow = await addCow();
      id = newId();
    });

    test('a weighing is not edited or added again', () async {
      await owner.send([owner.op(OpEntity.weighings, id, _weight(cow, 400))]);
      final results = await owner.pushWrong([
        owner.op(OpEntity.weighings, id, const {'kg': 500}),
        owner.op(OpEntity.weighings, id, _weight(cow, 500)),
      ]);
      expect(results.map((r) => r.error), [
        OpErrorCode.invalid,
        OpErrorCode.invalid,
      ]);
      expect((await owner.pullAll()).weighings.single.kg, 400);
    });

    _inBothOrders('two phones delete a weighing', (inOrder) async {
      await owner.send([owner.op(OpEntity.weighings, id, _weight(cow, 400))]);
      await inOrder([
        () => owner.send([owner.op(OpEntity.weighings, id, _deletion(1))]),
        () => worker.send([worker.op(OpEntity.weighings, id, _deletion(2))]),
      ]);
      expect((await owner.pullAll()).weighings.single.deletedAt, _minutes(1));
    });

    test('added and deleted in one request', () async {
      await owner.send([
        owner.op(OpEntity.weighings, id, _weight(cow, 400)),
        owner.op(OpEntity.weighings, id, _deletion(3)),
      ]);
      expect((await owner.pullAll()).weighings.single.deletedAt, _minutes(3));
    });

    test('a weighing of an animal that was deleted meanwhile', () async {
      await owner.send([owner.edit(cow, _deletion(1), at: _minutes(1))]);
      await worker.send([worker.op(OpEntity.weighings, id, _weight(cow, 400))]);
      final page = await owner.pullAll();
      expect(page.animals.single.deletedAt, isNotNull);
      expect(page.weighings.single.kg, 400);
    });

    test('a photo gets its path after the file is sent', () async {
      final path = '${farm.id}/$cow/$id.jpg';
      await owner.send([
        owner.op(OpEntity.photos, id, {
          'animal_id': cow,
          'taken_at': _minutes(0).toIso8601String(),
          'kind': 'side',
          'width': 1600,
          'height': 1200,
        }),
      ]);
      expect((await owner.pullAll()).photos.single.storagePath, isNull);
      await owner.send([
        owner.op(OpEntity.photos, id, {'storage_path': path}),
      ]);
      expect((await owner.pullAll()).photos.single.storagePath, path);
      await owner.send([owner.op(OpEntity.photos, id, _deletion(5))]);
      final photo = (await owner.pullAll()).photos.single;
      expect(photo.storagePath, path);
      expect(photo.deletedAt, _minutes(5));
    });

    test('there is nothing to change in a row that does not exist', () async {
      final results = await owner.push([
        owner.op(OpEntity.weighings, id, _deletion(1)),
        owner.op(OpEntity.photos, id, _deletion(1)),
        owner.op(OpEntity.photos, id, const {'storage_path': 'x'}),
        owner.edit(id, _deletion(1)),
        owner.edit(id, const {'tag': '1', 'species': 'cattle'}),
      ]);
      expect(results.map((r) => r.error).toSet(), {OpErrorCode.notFound});
    });
  });

  group('one tag on two animals', () {
    Future<Map<String, bool>> conflicts() async => {
      for (final a in (await owner.pullAll()).animals) a.id: a.tagConflict,
    };

    test('both are kept and marked until one is renamed', () async {
      final first = await addCow();
      final second = newId();
      await worker.send([worker.edit(second, _cow)]);
      expect(await conflicts(), {first: true, second: true});
      await worker.send([
        worker.edit(second, {'tag': '0413'}, at: _minutes(1)),
      ]);
      expect(await conflicts(), {first: false, second: false});
    });

    test('the mark goes when one is deleted', () async {
      final first = await addCow();
      final second = await addCow();
      expect(await conflicts(), {first: true, second: true});
      await owner.send([owner.edit(first, _deletion(1), at: _minutes(1))]);
      expect(await conflicts(), {first: false, second: false});
    });

    test('the mark goes when one leaves the herd and comes back '
        'with it', () async {
      final first = await addCow();
      final second = await addCow();
      await worker.send([
        worker.edit(first, const {
          'left_date': '2026-12-01',
          'left_reason': 'sold',
        }, at: _minutes(1)),
      ]);
      expect(await conflicts(), {first: false, second: false});
      await worker.send([
        worker.edit(first, const {
          'left_date': null,
          'left_reason': null,
        }, at: _minutes(2)),
      ]);
      expect(await conflicts(), {first: true, second: true});
    });

    test('the tag of an animal that left can be given to another', () async {
      final first = await addCow(const {
        'left_date': '2026-12-01',
        'left_reason': 'sold',
      });
      final second = await addCow();
      expect(await conflicts(), {first: false, second: false});
    });

    test('the mark reaches a phone that already has the animal', () async {
      final first = await addCow();
      final seen = (await owner.pullAll()).serverSeq;
      await worker.send([worker.edit(newId(), _cow)]);
      final page = await owner.api.pull(
        PullRequest(farmId: farm.id, since: seen),
      );
      expect(
        page.animals.singleWhere((a) => a.id == first).tagConflict,
        isTrue,
      );
    });

    test('the same tag on another farm does not matter', () async {
      final other = _Phone(owner.api, (await createFarm(ownerClient)).id);
      await other.send([other.edit(newId(), _cow)]);
      final id = await addCow();
      expect(await conflicts(), {id: false});
    });
  });

  group('access', () {
    test('a worker cannot delete an animal', () async {
      final id = await addCow();
      final results = await worker.push([
        worker.edit(id, _deletion(1), at: _minutes(1)),
        worker.edit(id, {'notes': 'x'}, at: _minutes(1)),
      ]);
      expect(results.map((r) => r.error), [OpErrorCode.forbidden, null]);
      final animal = await owner.animal(id);
      expect(animal.deletedAt, isNull);
      expect(animal.notes, 'x');
    });

    test('a stranger gets nothing', () async {
      final mine = await createFarm(ownerClient);
      final stranger = _Phone(worker.api, mine.id);
      final results = await stranger.push([stranger.edit(newId(), _cow)]);
      expect(results.single.error, OpErrorCode.forbidden);
      await expectLater(
        ServerSyncApi(workerClient)
            .pull(PullRequest(farmId: mine.id, since: 0)),
        throwsA(isA<NotAMemberException>()),
      );
      expect((await _Phone(owner.api, mine.id).pullAll()).animals, isEmpty);
    });

    test('a farm that is not on the server', () async {
      final phone = _Phone(owner.api, newId());
      final results = await phone.push([phone.edit(newId(), _cow)]);
      expect(results.single.error, OpErrorCode.forbidden);
    });

    test('an animal of another farm cannot be reached', () async {
      final theirs = _Phone(owner.api, (await createFarm(ownerClient)).id);
      final id = newId();
      await theirs.send([theirs.edit(id, _cow)]);
      final results = await owner.push([
        owner.edit(id, {'notes': 'x'}),
        owner.op(OpEntity.weighings, newId(), _weight(id, 400)),
        owner.edit(id, _cow),
      ]);
      expect(results.map((r) => r.error), [
        OpErrorCode.notFound,
        OpErrorCode.notFound,
        OpErrorCode.invalid,
      ]);
      final animal = await theirs.animal(id);
      expect(animal.notes, isNull);
      expect((await theirs.pullAll()).weighings, isEmpty);
    });
  });

  group('pull', () {
    test('gives everything in pages', () async {
      final animals = [for (var i = 0; i < 150; i++) newId()];
      await owner.send([
        for (final (i, id) in animals.indexed)
          owner.edit(id, {..._cow, 'tag': '$i'}),
      ]);
      final weighings = [for (var i = 0; i < 400; i++) newId()];
      for (var i = 0; i < 400; i += 200) {
        await owner.send([
          for (var j = i; j < i + 200; j++)
            owner.op(
              OpEntity.weighings,
              weighings[j],
              _weight(animals[j % 150], 300 + j / 10),
            ),
        ]);
      }
      final got = <String>[];
      var since = 0;
      var pages = 0;
      while (true) {
        final page = await worker.api.pull(
          PullRequest(farmId: farm.id, since: since),
        );
        pages++;
        got.addAll(page.animals.map((a) => a.id));
        got.addAll(page.weighings.map((w) => w.id));
        expect(page.serverSeq, greaterThan(since));
        since = page.serverSeq;
        if (!page.hasMore) break;
      }
      expect(pages, greaterThan(1));
      expect(got, hasLength(550));
      expect(got.toSet(), {...animals, ...weighings});

      final end = await worker.api.pull(
        PullRequest(farmId: farm.id, since: since),
      );
      expect(end.serverSeq, since);
      expect(end.hasMore, isFalse);
      expect([...end.animals, ...end.weighings, ...end.photos], isEmpty);
      expect(end.hayConfig, isNull);
      expect(end.members, hasLength(2));
    });

    test('drawings make a page shorter', () async {
      final avatar = 'x' * 28000;
      for (var i = 0; i < 2; i++) {
        await owner.send([
          for (var j = 0; j < 5; j++)
            owner.edit(newId(), {..._cow, 'tag': '$i-$j', 'avatar': avatar}),
        ]);
      }
      var since = 0;
      var count = 0;
      PullResponse page;
      do {
        page = await owner.api.pull(PullRequest(farmId: farm.id, since: since));
        expect(jsonEncode(page.toJson()).length, lessThan(200000));
        expect(page.animals, isNotEmpty);
        count += page.animals.length;
        since = page.serverSeq;
      } while (page.hasMore);
      expect(count, 10);
    });

    test('misses nothing while other phones are sending', () async {
      final cow = await addCow();
      final sent = <String>{};
      final random = Random(1);
      Future<void> sender(_Phone phone) async {
        for (var i = 0; i < 8; i++) {
          final ids = [for (var j = 0; j <= random.nextInt(5); j++) newId()];
          await phone.send([
            for (final id in ids)
              phone.op(OpEntity.weighings, id, _weight(cow, 400)),
          ]);
          sent.addAll(ids);
        }
      }

      final senders = [
        for (var i = 0; i < 6; i++)
          sender(_Phone(i.isEven ? owner.api : worker.api, farm.id)),
      ];
      var sending = true;
      final done = Future.wait(senders).whenComplete(() => sending = false);
      final got = <String>{};
      var since = 0;
      while (true) {
        final last = !sending;
        final page = await owner.api.pull(
          PullRequest(farmId: farm.id, since: since),
        );
        got.addAll(page.weighings.map((w) => w.id));
        since = page.serverSeq;
        if (last && !page.hasMore) break;
      }
      await done;
      expect(got, sent);
    });
  });

  test('every patch that the contract refuses is refused', () async {
    final cow = await addCow();
    final weighing = _weight(cow, 400);
    final photoWeight = {
      ...weighing,
      'source': 'photo',
      'kg_low': 370,
      'kg_high': 430,
      'model_version': 'v1',
    };
    const measurements = {
      'distance_m': 2.8,
      'angle_deg': 6.5,
      'depth_valid_ratio': 0.9,
      'frames_used': 3,
      'quality': 0.8,
    };
    final photo = {
      'animal_id': cow,
      'taken_at': '2026-12-01T05:00:00.000Z',
      'kind': 'side',
      'width': 1600,
      'height': 1200,
    };
    Map<String, Object?> without(Map<String, Object?> patch, String field) =>
        {...patch}..remove(field);
    final wrong = <(OpEntity, String, List<Map<String, Object?>>)>[
      (
        OpEntity.animals,
        cow,
        [
          {},
          {'color': 'red'},
          {'farm_id': farm.id},
          {'tag_conflict': false},
          {'field_ts': <String, String>{}},
          {'tag': null},
          {'tag': ''},
          {'tag': ' 12'},
          {'tag': '12 '},
          {'tag': 'x' * 41},
          {'tag': 12},
          {'species': 'goat'},
          {'sex': null},
          {'breed': 5},
          {'birth_date': '25.12.2026'},
          {'birth_date': '2026-12-01T05:00:00Z'},
          {'birth_approx': null},
          {'birth_approx': 'yes'},
          {'photo_id': 'x'},
          {'avatar': 'x' * 28001},
          {'is_example': 0},
          {'tag_temp': null},
          {'old_tags': null},
          {'old_tags': '0412'},
          {
            'old_tags': ['0412', ''],
          },
          {
            'old_tags': [412],
          },
          {'registered_date': '2026-12'},
          {'due_date': 4},
          {'sale_price': -1},
          {'sale_price': 0.5},
          {'sale_price': 2147483648},
          {'sale_date': '2026-12-01'},
          {'left_date': '2026-12-01'},
          {'left_date': null},
          {'left_reason': 'sold'},
          {'left_reason': null},
          {'left_date': '2026-12-01', 'left_reason': null},
          {'left_date': null, 'left_reason': 'sold'},
          {'left_date': '2026-12-01', 'left_reason': 'gift'},
          {'deleted_at': null},
          {'deleted_at': '2026-12-01'},
          {'deleted_at': '2026-12-01T05:00:00'},
          {'deleted_at': '2026-12-01T05:00:00+05:00'},
        ],
      ),
      (
        OpEntity.weighings,
        newId(),
        [
          for (final field in _weight(cow, 1).keys) without(weighing, field),
          {...weighing, 'kg': 0},
          {...weighing, 'kg': 1500},
          {...weighing, 'kg': '400'},
          {...weighing, 'source': 'guess'},
          {...weighing, 'created_by': newId()},
          {...weighing, 'deleted_at': '2026-12-01T05:00:00.000Z'},
          for (final field in ['kg_low', 'kg_high', 'model_version'])
            without(photoWeight, field),
          {...photoWeight, 'kg_low': null},
          {
            ...photoWeight,
            'measurements': {...measurements, 'angle_deg': null},
          },
          {
            ...photoWeight,
            'measurements': {...measurements, 'heart_girth_cm': 0},
          },
          {
            ...photoWeight,
            'measurements': {...measurements, 'frames_used': 1.5},
          },
          {
            ...photoWeight,
            'measurements': {...measurements, 'quality': 1.1},
          },
          {
            ...photoWeight,
            'measurements': {...measurements, 'color': 'red'},
          },
          {'deleted_at': '2026-12-01T05:00:00.000Z', 'kg': 400},
        ],
      ),
      (
        OpEntity.photos,
        newId(),
        [
          for (final field in photo.keys) without(photo, field),
          {...photo, 'kind': 'front'},
          {...photo, 'width': 0},
          {...photo, 'height': 1.5},
          {...photo, 'storage_path': 'x'},
          {'storage_path': ''},
          {'storage_path': null},
        ],
      ),
      (
        OpEntity.hayConfig,
        farm.id,
        [
          {},
          {'days_on_hay': 367},
          {'days_on_hay': 1.5},
          {'stock_t': -1},
          {'stock_t': null},
          {'stock_date': '25.12.2026'},
          {'bale_kg': 0},
          {'bale_kg': 2001},
          {'bale_kg': 250.5},
          {'winters': null},
          {'winters': <String, num>{}},
          {
            'winters': {'2026-11': 180},
          },
          {
            'winters': {'2026-11-01': 367},
          },
          {
            'winters': {'2026-11-01': null},
          },
          {'frost': 20},
          {'frost': <String, num>{}},
          {
            'frost': {'25.12.2026': 20},
          },
          {
            'frost': {'2026-12-25': 101},
          },
          {
            'frost': {'2026-12-25': 0.5},
          },
          {'norms': 5},
          {'norms': <String, num>{}},
          {
            'norms': {'cow': -1},
          },
          {
            'norms': {'goat': 1},
          },
          {
            'norms': {'cow@2026-12-25': null},
          },
          {
            'norms': {'cow@': 1},
          },
          {
            'norms': {'2026-12-25': 1},
          },
          {
            'norms': {'cow@2026-12-25@2026-12-26': 1},
          },
        ],
      ),
      (
        OpEntity.farms,
        farm.id,
        [
          {},
          {'name': ''},
          {'region': null},
          {'join_code': 'AAAAAA'},
          {'settings': <String, num>{}},
          {
            'settings': {'calf_until_months': 601},
          },
          {
            'settings': {'calf_until_months': null},
          },
        ],
      ),
    ];
    final before = await owner.pullAll();
    for (final (entity, id, patches) in wrong) {
      final ops = [for (final patch in patches) owner.op(entity, id, patch)];
      for (final op in ops) {
        expect(contractErrors('op', op.toJson()), isNotEmpty, reason: '$op');
      }
      // Past the check of the request in CheckedSyncApi.
      final response = await ServerSyncApi(ownerClient)
          .push(PushRequest(farmId: farm.id, ops: ops));
      for (final (i, result) in response.results.indexed) {
        expect(result.error, OpErrorCode.invalid, reason: '${ops[i]}');
      }
    }
    expect(
      (await owner.pullAll()).copyWith(hayConfig: null),
      before.copyWith(hayConfig: null),
    );
  });

  test('values that the contract allows and the server does not', () async {
    final cow = await addCow();
    final before = (await owner.pullAll()).hayConfig;
    final weighing = _weight(cow, 400);
    final results = await owner.push([
      owner.edit(cow, {'birth_date': '2026-02-30'}),
      owner.edit(cow, {'notes': 'a\u0000b'}),
      owner.op(OpEntity.weighings, newId(), {...weighing, 'kg': 0.01}),
      owner.op(OpEntity.weighings, newId(), {...weighing, 'kg_low': 401}),
      owner.op(OpEntity.hayConfig, farm.id, {'stock_t': 1e9}),
      owner.op(OpEntity.hayConfig, farm.id, {
        'winters': {'2026-02-30': 180},
      }),
      owner.op(OpEntity.hayConfig, farm.id, {
        'frost': {'2026-13-01': 10},
      }),
      owner.op(OpEntity.hayConfig, farm.id, {
        'norms': {'cow@2026-12-00': 10},
      }),
      owner.edit(cow, {'notes': 'good'}, at: _minutes(1)),
    ]);
    expect(results.map((r) => r.error), [
      for (var i = 0; i < 8; i++) OpErrorCode.invalid,
      null,
    ]);
    final after = await owner.pullAll();
    expect(after.animals.single.notes, 'good');
    expect(after.hayConfig, before);
  });
}
