import 'package:drift/drift.dart';

import '../../domain/models/models.dart';
import '../remote/auth_client.dart';
import '../schema/app_database.dart';
import '../services/farm_membership.dart';
import 'local_farm_repository.dart';
import 'local_store.dart';
import 'rows.dart';

class LocalFarmMembership implements FarmMembership {
  LocalFarmMembership(this._store, this._auth);

  final LocalStore _store;
  final AuthClient _auth;
  AppDatabase get _db => _store.db;

  @override
  Stream<String?> watchUserId() =>
      _db.select(_db.syncStates).map((phone) => phone.userId).watchSingle();

  @override
  Future<Farm> create({required String name, String? displayName}) async {
    // Queued as any other change: an older name may already wait in the queue,
    // and it must not win over this one.
    await LocalFarmRepository(_store).rename(name);
    final registered = await _auth.createFarm(
      await _farm(),
      displayName: displayName,
    );
    return _db.transaction(() async {
      await _saveCode(registered.joinCode);
      await _signedIn(registered, MemberRole.owner, displayName);
      return _farm();
    });
  }

  @override
  Future<Farm?> join(String code, {String? displayName}) async {
    final farm = await _auth.joinFarm(code, displayName: displayName);
    if (farm != null) {
      await _db.transaction(() async {
        await _moveTo(farm);
        await _signedIn(farm, MemberRole.worker, displayName);
      });
    }
    return farm;
  }

  @override
  Future<Farm?> restore(String key) async {
    final farm = (await _auth.useRecoveryKey(key)).firstOrNull;
    if (farm != null) {
      await _db.transaction(() async {
        await _moveTo(farm);
        await _signedIn(farm, null, null);
      });
    }
    return farm;
  }

  @override
  Future<void> changeCode() async =>
      _saveCode(await _auth.changeJoinCode((await _farm()).id));

  @override
  Future<void> removeMember(String userId) async {
    final code = await _auth.removeMember((await _farm()).id, userId);
    await _db.transaction(() async {
      await (_db.delete(
        _db.farmMembers,
      )..where((member) => member.userId.equals(userId))).go();
      await _saveCode(code);
    });
  }

  @override
  Future<String> createRecoveryKey() => _auth.createRecoveryKey();

  Future<Farm> _farm() => _db.select(_db.farms).getSingle();

  Future<void> _saveCode(String? code) =>
      _db.update(_db.farms).write(FarmsCompanion(joinCode: Value(code)));

  /// From here on the phone syncs, from the first row of the farm.
  ///
  /// [role] is null when only the server knows it. The first sync replaces the
  /// list of members.
  Future<void> _signedIn(
    Farm farm,
    MemberRole? role,
    String? displayName,
  ) async {
    final userId = _auth.userId!;
    await _db.delete(_db.farmMembers).go();
    if (role != null) {
      await _db
          .into(_db.farmMembers)
          .insert(
            FarmMembersCompanion.insert(
              farmId: farm.id,
              userId: userId,
              role: role,
              displayName: Value(displayName),
              createdAt: DateTime.now().toUtc(),
            ),
          );
    }
    await _db
        .update(_db.syncStates)
        .write(
          SyncStatesCompanion(
            farmId: Value(farm.id),
            userId: Value(userId),
            serverSeq: const Value(0),
          ),
        );
  }

  /// Puts the rows of this phone into [farm]. Its name, settings and hay stay
  /// as the owner has set them, so changes of the old ones are not sent.
  Future<void> _moveTo(Farm farm) async {
    if ((await _farm()).id == farm.id) return _saveCode(farm.joinCode);

    await _db.delete(_db.farms).go();
    await _db.into(_db.farms).insert(farm.toRow());
    await _db.delete(_db.hayConfigs).go();
    await _db.into(_db.hayConfigs).insert(HayConfig(farmId: farm.id).toRow());
    await (_db.delete(_db.ops)..where(
          (op) =>
              op.entity.equalsValue(OpEntity.farms) |
              op.entity.equalsValue(OpEntity.hayConfig),
        ))
        .go();
    final id = Value(farm.id);
    await _db.update(_db.animals).write(AnimalsCompanion(farmId: id));
    await _db.update(_db.weighings).write(WeighingsCompanion(farmId: id));
    await _db.update(_db.photos).write(PhotosCompanion(farmId: id));
  }
}
