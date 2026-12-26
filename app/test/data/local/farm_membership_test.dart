import 'package:app/data/local/local_farm.dart';
import 'package:app/data/remote/auth_client.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/data/services/farm_membership.dart';
import 'package:app/domain/models/models.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

const _me = '00000000-0000-4000-8000-0000000000b0';
const _other = '00000000-0000-4000-8000-0000000000c0';

final _ownersFarm = Farm(
  id: '00000000-0000-7000-8000-0000000000a1',
  name: 'Ферма владельца',
  joinCode: 'TEST22',
  settings: const FarmSettings(calfUntilMonths: 10),
  createdAt: DateTime.utc(2026),
);

/// The server that knows one farm.
class _Server implements AuthClient {
  Exception? failure;

  /// What happens on the phone while the server is answering.
  Future<void> Function()? meanwhile;

  /// Farms that the key opens, the last one first.
  var farmsOfKey = [_ownersFarm];
  final created = <(Farm, String?)>[];

  /// Farms that the person got into by code.
  final joined = <String>[];
  final removed = <(String, String)>[];

  T _answer<T>(T value) => failure == null ? value : throw failure!;

  @override
  String? get userId => _me;

  @override
  Future<Farm> createFarm(Farm farm, {String? displayName}) async {
    created.add((farm, displayName));
    await meanwhile?.call();
    return _answer(farm.copyWith(joinCode: 'NEW234'));
  }

  @override
  Future<Farm?> joinFarm(
    String code, {
    String? displayName,
    String? only,
  }) async {
    if (code != 'TEST22') return _answer(null);
    if (only == null || only == _ownersFarm.id) joined.add(_ownersFarm.id);
    await meanwhile?.call();
    return _answer(_ownersFarm);
  }

  @override
  Future<List<Farm>> useRecoveryKey(String key) async =>
      _answer(key == 'KEY' ? farmsOfKey : const []);

  @override
  Future<String> createRecoveryKey() async => _answer('KEY');

  @override
  Future<String> changeJoinCode(String farmId) async => _answer('CHANGE');

  @override
  Future<String> removeMember(String farmId, String userId) async {
    removed.add((farmId, userId));
    return _answer('AFTER2');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppDatabase db;
  late LocalFarm local;
  late _Server server;
  late FarmMembership membership;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    local = await LocalFarm.open(db, farmName: 'Ферма');
    server = _Server();
    membership = local.membership(server);
  });
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  tearDown(() => db.close());

  Future<Farm> farm() => local.farm.watch().first;
  Future<SyncState> phone() => db.select(db.syncStates).getSingle();
  Future<List<Op>> ops() => db.select(db.ops).get();
  Future<List<(String, MemberRole)>> members() async => [
    for (final m in await local.farm.watchMembers().first) (m.userId, m.role),
  ];
  Future<void> addAnimal() async {
    final id = await local.animals.add(
      const AnimalDraft(tag: '1', species: Species.cattle, sex: Sex.female),
    );
    await local.weighings.add(
      id,
      WeighingDraft(date: CalendarDate(2026, 12, 1), kg: 400),
    );
  }

  Future<void> addAnimal2() => local.animals.add(
    const AnimalDraft(tag: '2', species: Species.cattle, sex: Sex.female),
  );

  /// The farm that every row on the phone belongs to.
  Future<Set<String>> owners() async => {
    (await farm()).id,
    (await phone()).farmId,
    (await local.hay.watch().first).farmId,
    for (final row in await db.select(db.animals).get()) row.farmId,
    for (final row in await db.select(db.weighings).get()) row.farmId,
    for (final row in await db.select(db.photos).get()) row.farmId,
  };

  test('before anything the farm is only on this phone', () async {
    expect(await membership.watchUserId().first, isNull);
    expect(await local.isOnServer(), isFalse);
  });

  group('creating the farm', () {
    test('registers the farm of this phone with its animals', () async {
      await addAnimal();
      final before = await farm();
      await db
          .update(db.syncStates)
          .write(const SyncStatesCompanion(serverSeq: Value(5)));
      final created = (await membership.create(
        name: ' Новая ',
        displayName: 'Иван',
      ))!;
      expect((created.id, created.name), (before.id, 'Новая'));
      expect(created.joinCode, 'NEW234');
      expect(await farm(), created);
      expect(server.created.single.$1.name, 'Новая');
      expect(server.created.single.$2, 'Иван');
      expect(await membership.watchUserId().first, _me);
      expect(await local.isOnServer(), isTrue);
      expect((await phone()).serverSeq, 0);
      expect(await members(), [(_me, MemberRole.owner)]);
      expect(await owners(), {before.id});
      expect((await ops()).map((o) => o.entity), [
        OpEntity.animals,
        OpEntity.weighings,
        OpEntity.farms, // The new name.
      ]);
    });

    test('without a network leaves the phone as it was', () async {
      server.failure = const AuthFailure(AuthFailureKind.network, 'x');
      await expectLater(
        membership.create(name: 'Новая'),
        throwsA(isA<AuthFailure>()),
      );
      expect(await membership.watchUserId().first, isNull);
      expect((await farm()).joinCode, isNull);
      server.failure = null;
      await membership.create(name: 'Новая');
      expect(await membership.watchUserId().first, _me);
    });

    test('is refused when another phone owns it on the server', () async {
      await addAnimal();
      server.failure = const AuthFailure(AuthFailureKind.forbidden, 'x');
      expect(await membership.create(name: 'Ферма'), isNull);
      expect(await membership.watchUserId().first, isNull);
      expect((await farm()).joinCode, isNull);
      expect(await local.animals.watchHerd().first, hasLength(1));
    });

    test('changes nothing on a phone that has opened a backup before the '
        'answer', () async {
      final fromBackup = newId();
      server.meanwhile = () async {
        await db.update(db.farms).write(FarmsCompanion(id: Value(fromBackup)));
        await db
            .update(db.syncStates)
            .write(SyncStatesCompanion(farmId: Value(fromBackup)));
      };
      await expectLater(
        membership.create(name: 'Новая'),
        throwsA(isA<AuthFailure>()),
      );
      expect((await phone()).farmId, fromBackup);
      expect((await phone()).userId, isNull);
      expect((await farm()).joinCode, isNull);
    });

    test('needs a name', () async {
      await expectLater(membership.create(name: ' '), throwsArgumentError);
      expect(server.created, isEmpty);
    });
  });

  group('joining', () {
    test('moves the animals of this phone to the farm of the owner', () async {
      await addAnimal();
      await db
          .into(db.photos)
          .insert(
            PhotosCompanion.insert(
              id: newId(),
              farmId: (await farm()).id,
              animalId: newId(),
              takenAt: DateTime.utc(2026),
              kind: PhotoKind.side,
              width: 1,
              height: 1,
            ),
          );
      await local.farm.rename('Моя');
      await local.hay.setStock(7);
      final joined = await membership.join('TEST22', displayName: 'Иван');
      expect(joined, _ownersFarm);
      expect(await farm(), _ownersFarm);
      expect(await owners(), {_ownersFarm.id});
      expect(await local.animals.watchHerd().first, hasLength(1));
      expect(await membership.watchUserId().first, _me);
      expect(await members(), [(_me, MemberRole.worker)]);
      // The name and the hay of the owner stay as they are.
      expect((await ops()).map((o) => o.entity), [
        OpEntity.animals,
        OpEntity.weighings,
      ]);
      expect((await local.hay.watch().first).stockT, 0);
    });

    test('leaves animals that the server has in another farm there', () async {
      await addAnimal();
      // As in a backup of a phone that had sent everything.
      await db.delete(db.ops).go();
      final before = await farm();
      final animal = await db.select(db.animals).getSingle();
      // The server cannot create the animal from this.
      await local.animals.edit(
        from: animal,
        to: animal.copyWith(species: Species.sheep),
      );
      await expectLater(
        membership.join('TEST22'),
        throwsA(isA<HerdTakenException>()),
      );
      expect(server.joined, isEmpty);
      expect(await owners(), {before.id});
      expect((await phone()).userId, isNull);
      expect(await ops(), hasLength(1));
    });

    test('with a wrong code changes nothing', () async {
      final before = await farm();
      expect(await membership.join('000000'), isNull);
      expect(await farm(), before);
      expect(await membership.watchUserId().first, isNull);
    });
  });

  group('on a phone that is already in a farm of the server', () {
    /// The farm on this phone as if it was joined long ago and synced.
    Future<void> syncedFarm(String id) async {
      await addAnimal();
      await local.hay.setStock(7);
      await db.delete(db.ops).go();
      await db.update(db.farms).write(FarmsCompanion(id: Value(id)));
      await db
          .update(db.hayConfigs)
          .write(HayConfigsCompanion(farmId: Value(id)));
      await db.update(db.animals).write(AnimalsCompanion(farmId: Value(id)));
      await db
          .update(db.weighings)
          .write(WeighingsCompanion(farmId: Value(id)));
      await db
          .update(db.syncStates)
          .write(
            SyncStatesCompanion(
              farmId: Value(id),
              userId: const Value(_me),
              serverSeq: const Value(40),
            ),
          );
    }

    /// The server refuses everything from a person who was removed.
    Future<void> refuseAll() => db
        .update(db.ops)
        .write(
          OpsCompanion(
            status: const Value(OpStatus.failed),
            error: Value(OpErrorCode.forbidden.code),
          ),
        );

    test('a removed worker comes back with everything not sent', () async {
      await syncedFarm(_ownersFarm.id);
      await local.hay.setStock(9);
      await refuseAll();
      await membership.join('TEST22');
      expect((await farm()).joinCode, 'TEST22');
      expect((await phone()).serverSeq, 0);
      expect(await local.animals.watchHerd().first, hasLength(1));
      expect((await local.hay.watch().first).stockT, 9);
      expect(server.joined, [_ownersFarm.id]);
      // The server takes it now.
      final op = (await ops()).single;
      expect((op.status, op.error), (OpStatus.pending, null));
    });

    test('another farm does not get the herd of the first', () async {
      await syncedFarm(newId());
      await membership.join('TEST22');
      expect(await owners(), {_ownersFarm.id});
      expect(await db.select(db.animals).get(), isEmpty);
      expect(await db.select(db.weighings).get(), isEmpty);
      expect((await local.hay.watch().first).stockT, 0);
    });

    test('refused changes are lost only when the person agrees', () async {
      final first = newId();
      await syncedFarm(first);
      await addAnimal2();
      await local.hay.setStock(9);
      await refuseAll();
      await expectLater(
        membership.join('TEST22'),
        throwsA(
          isA<RefusedChangesException>().having((e) => e.count, 'count', 2),
        ),
      );
      expect(server.joined, isEmpty);
      expect(await owners(), {first});
      expect(await local.animals.watchHerd().first, hasLength(2));
      expect(await ops(), hasLength(2));
      expect((await phone()).serverSeq, 40);

      expect(await membership.join('TEST22', forgetRefused: true), _ownersFarm);
      expect(server.joined, [_ownersFarm.id]);
      expect(await owners(), {_ownersFarm.id});
      expect(await db.select(db.animals).get(), isEmpty);
      expect(await ops(), isEmpty);
    });

    test('changes that can still be sent are not thrown away', () async {
      final first = newId();
      await syncedFarm(first);
      await addAnimal2();
      await expectLater(
        membership.join('TEST22', forgetRefused: true),
        throwsA(isA<AuthFailure>()),
      );
      expect(server.joined, isEmpty);
      expect(await owners(), {first});
      expect(await ops(), hasLength(1));
      expect((await phone()).serverSeq, 40);
    });
  });

  test('the phone does not go where the server has not let it in', () async {
    await addAnimal();
    await db
        .update(db.syncStates)
        .write(const SyncStatesCompanion(userId: Value(_me)));
    final before = await farm();
    // The changes leave while the server is answering whose code it is.
    server.meanwhile = () => db.delete(db.ops).go();
    await expectLater(membership.join('TEST22'), throwsA(isA<AuthFailure>()));
    expect(server.joined, isEmpty);
    expect(await owners(), {before.id});

    expect(await membership.join('TEST22'), _ownersFarm);
    expect(await owners(), {_ownersFarm.id});
  });

  test('a recovery key opens the farm on this phone', () async {
    await addAnimal();
    expect(await membership.restore('WRONG'), isNull);
    expect(await membership.watchUserId().first, isNull);
    expect(await membership.restore('KEY'), _ownersFarm);
    expect(await owners(), {_ownersFarm.id});
    expect(await membership.watchUserId().first, _me);
    // The server tells the role with the first sync.
    expect(await members(), isEmpty);
  });

  test('a key of the farm that is already here keeps its hay', () async {
    await db.update(db.farms).write(FarmsCompanion(id: Value(_ownersFarm.id)));
    await db
        .update(db.hayConfigs)
        .write(HayConfigsCompanion(farmId: Value(_ownersFarm.id)));
    await db
        .update(db.syncStates)
        .write(SyncStatesCompanion(farmId: Value(_ownersFarm.id)));
    await local.hay.setStock(7);
    server.farmsOfKey = [_ownersFarm.copyWith(id: newId()), _ownersFarm];
    expect(await membership.restore('KEY'), _ownersFarm);
    expect((await local.hay.watch().first).stockT, 7);
    expect(await ops(), hasLength(1));
  });

  group('the owner', () {
    setUp(() => membership.create(name: 'Новая'));

    test('changes the code', () async {
      await membership.changeCode();
      expect((await farm()).joinCode, 'CHANGE');
    });

    test('removes a worker and gets a new code', () async {
      final id = (await farm()).id;
      await db
          .into(db.farmMembers)
          .insert(
            FarmMembersCompanion.insert(
              farmId: id,
              userId: _other,
              role: MemberRole.worker,
              createdAt: DateTime.utc(2026),
            ),
          );
      await membership.removeMember(_other);
      expect(server.removed, [(id, _other)]);
      expect(await members(), [(_me, MemberRole.owner)]);
      expect((await farm()).joinCode, 'AFTER2');
    });

    test('gets a recovery key', () async {
      expect(await membership.createRecoveryKey(), 'KEY');
    });
  });
}
