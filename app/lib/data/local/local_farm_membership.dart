import 'package:drift/drift.dart';

import '../../domain/models/models.dart';
import '../../sync/sync_store.dart';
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
  Future<Farm?> create({required String name, String? displayName}) async {
    // Queued as any other change: an older name may already wait in the queue,
    // and it must not win over this one.
    await LocalFarmRepository(_store).rename(name);
    final Farm registered;
    try {
      registered = await _auth.createFarm(
        await _farm(),
        displayName: displayName,
      );
    } on AuthFailure catch (failure) {
      if (failure.kind == AuthFailureKind.forbidden) return null;
      rethrow;
    }
    return _db.transaction(() async {
      await _saveCode(registered.joinCode);
      await _signedIn(registered, MemberRole.owner, displayName);
      return _farm();
    });
  }

  @override
  Future<Farm?> join(
    String code, {
    String? displayName,
    bool forgetRefused = false,
  }) async {
    final farm = await _auth.joinFarm(code, displayName: displayName);
    if (farm != null) {
      await _db.transaction(() async {
        await _moveTo(farm, forgetRefused: forgetRefused);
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

  /// Opens [farm] on this phone. Its name, settings and hay stay as the owner
  /// has set them.
  Future<void> _moveTo(Farm farm, {bool forgetRefused = false}) async {
    final phone = await _db.select(_db.syncStates).getSingle();
    if (phone.farmId == farm.id) {
      await _saveCode(farm.joinCode);
      // The server refuses everything from a person who was removed, and takes
      // it when they are back.
      await SyncStore(_db).queueFailedAgain();
      return;
    }

    if (phone.userId == null) {
      await _takeAnimalsTo(farm);
    } else {
      await _forgetAnimals(evenRefused: forgetRefused);
    }
    await _db.delete(_db.farms).go();
    await _db.into(_db.farms).insert(farm.toRow());
    await _db.delete(_db.hayConfigs).go();
    await _db.into(_db.hayConfigs).insert(HayConfig(farmId: farm.id).toRow());
  }

  /// The farm was only on this phone, so its animals go to the new one. Their
  /// changes wait in the queue without the id of a farm.
  Future<void> _takeAnimalsTo(Farm farm) async {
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

  /// The animals belong to another farm of the server and stay there.
  Future<void> _forgetAnimals({required bool evenRefused}) async {
    final unsent = await _db.select(_db.ops).get();
    if (unsent.any((op) => op.status != OpStatus.failed)) {
      // They go to the server by themselves in a minute, then this will work.
      throw const AuthFailure(
        AuthFailureKind.unknown,
        'Changes of the previous farm are not sent yet',
      );
    }
    if (unsent.isNotEmpty && !evenRefused) {
      throw RefusedChangesException(unsent.length);
    }
    await _db.delete(_db.ops).go();
    await _db.delete(_db.animals).go();
    await _db.delete(_db.weighings).go();
    await _db.delete(_db.photos).go();
  }
}
