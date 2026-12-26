import 'dart:async';

import 'package:flutter_riverpod/misc.dart';

import '../../domain/models/models.dart';
import '../providers.dart';
import '../remote/auth_client.dart';
import '../repositories/animal_repository.dart';
import '../repositories/farm_repository.dart';
import '../repositories/hay_repository.dart';
import '../repositories/weighing_repository.dart';
import '../services/farm_membership.dart';
import '../services/lidar_weigh_service.dart';
import '../services/sync_service.dart';

/// A farm in memory, for widget tests and for building screens before the
/// database is ready.
///
/// ```dart
/// final farm = FakeFarm();
/// await farm.animals.add(const AnimalDraft(tag: '0412', ...));
/// await tester.pumpWidget(
///   ProviderScope(overrides: farm.overrides, child: const MalEsebiApp()),
/// );
/// ```
class FakeFarm {
  FakeFarm({DateTime Function()? now, this.hasServer = true})
    : _now = now ?? DateTime.now;

  /// False for an app that was built without the address of a server.
  final bool hasServer;

  final DateTime Function() _now;
  final _changes = StreamController<void>.broadcast(sync: true);
  final _animals = <String, Animal>{};
  final _weighings = <String, Weighing>{};
  final String _farmId = newId();

  late Farm _farm = Farm(id: _farmId, name: 'Test', createdAt: _now().toUtc());
  late HayConfig _hay = HayConfig(farmId: _farmId);
  List<FarmMember> _members = const [];

  late final AnimalRepository animals = _FakeAnimals(this);
  late final WeighingRepository weighings = _FakeWeighings(this);
  late final HayRepository hay = _FakeHay(this);
  late final FarmRepository farm = _FakeFarmRepository(this);
  late final membership = FakeFarmMembership(this);
  final sync = FakeSyncService();
  final lidar = FakeLidarWeighService();

  List<Override> get overrides => [
    animalRepositoryProvider.overrideWithValue(animals),
    weighingRepositoryProvider.overrideWithValue(weighings),
    hayRepositoryProvider.overrideWithValue(hay),
    farmRepositoryProvider.overrideWithValue(farm),
    farmMembershipProvider.overrideWithValue(hasServer ? membership : null),
    syncServiceProvider.overrideWithValue(sync),
    lidarWeighServiceProvider.overrideWithValue(lidar),
  ];

  set members(List<FarmMember> value) {
    _members = value;
    _changes.add(null);
  }

  /// Puts an animal in as if it came from the server.
  void receive(Animal animal) {
    _animals[animal.id] = animal;
    _changes.add(null);
  }

  Iterable<Animal> get _live =>
      _animals.values.where((a) => a.deletedAt == null);

  List<Weighing> _history(String animalId) =>
      _weighings.values
          .where((w) => w.animalId == animalId && w.deletedAt == null)
          .toList()
        ..sort((a, b) {
          final byDate = b.date.compareTo(a.date);
          return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
        });

  Stream<T> _watch<T>(T Function() read) => Stream.multi((listener) {
    listener.add(read());
    final changes = _changes.stream.listen((_) => listener.add(read()));
    listener.onCancel = changes.cancel;
  });
}

class _FakeAnimals implements AnimalRepository {
  _FakeAnimals(this._f);

  final FakeFarm _f;

  @override
  Stream<List<HerdEntry>> watchHerd() => _f._watch(
    () => [
      for (final a in _f._live)
        HerdEntry(
          id: a.id,
          tag: a.tag,
          species: a.species,
          sex: a.sex,
          birthDate: a.birthDate,
          birthApprox: a.birthApprox,
          hasAvatar: a.avatar != null,
          isExample: a.isExample,
          tagConflict: a.tagConflict,
          lastWeighing: _f._history(a.id).firstOrNull,
        ),
    ],
  );

  @override
  Stream<Animal?> watchAnimal(String id) =>
      _f._watch(() => _f._live.where((a) => a.id == id).firstOrNull);

  @override
  Future<Animal?> findByTag(String tag) async => _byTag(tag.trim());

  @override
  Future<String?> avatar(String id) async => _f._animals[id]?.avatar;

  @override
  Future<String> add(AnimalDraft draft, {WeighingDraft? firstWeighing}) async {
    final tag = _freeTag(draft.tag);
    if (firstWeighing != null) _checkWeight(firstWeighing.kg);
    final id = _insert(draft, tag);
    if (firstWeighing != null) {
      await _f.weighings.add(id, firstWeighing);
    }
    _f._changes.add(null);
    return id;
  }

  @override
  Future<BatchResult> addBatch(List<AnimalDraft> drafts) async {
    if (drafts.length > AnimalRepository.maxBatch) {
      throw ArgumentError.value(drafts.length, 'drafts.length');
    }
    var skipped = 0;
    for (final draft in drafts) {
      try {
        _insert(draft, _freeTag(draft.tag));
      } on TagTakenException {
        skipped++;
      }
    }
    _f._changes.add(null);
    return BatchResult(added: drafts.length - skipped, skipped: skipped);
  }

  @override
  Future<void> edit({required Animal from, required Animal to}) async {
    final before = from.toJson();
    final after = to.toJson();
    final changed = {
      for (final field in after.keys)
        if ('${before[field]}' != '${after[field]}') field: after[field],
    };
    if (changed.containsKey('tag')) {
      changed['tag'] = _freeTag(to.tag, except: to.id);
    }
    final current = _f._animals[to.id]!;
    _f._animals[to.id] = Animal.fromJson({...current.toJson(), ...changed})
        .copyWith(updatedAt: _f._now().toUtc());
    _f._changes.add(null);
  }

  @override
  Future<void> delete(String id) async {
    _f._animals.update(id, (a) => a.copyWith(deletedAt: _f._now().toUtc()));
    _f._changes.add(null);
  }

  @override
  Future<int> deleteExamples() async {
    final examples = _f._live.where((a) => a.isExample).toList();
    for (final a in examples) {
      _f._animals[a.id] = a.copyWith(deletedAt: _f._now().toUtc());
    }
    _f._changes.add(null);
    return examples.length;
  }

  Animal? _byTag(String tag) => _f._live.where((a) => a.tag == tag).firstOrNull;

  String _freeTag(String raw, {String? except}) {
    final tag = raw.trim();
    if (tag.isEmpty) throw const EmptyTagException();
    final taken = _byTag(tag);
    if (taken != null && taken.id != except) throw TagTakenException(tag);
    return tag;
  }

  String _insert(AnimalDraft draft, String tag) {
    final id = newId();
    _f._animals[id] = Animal(
      id: id,
      farmId: _f._farmId,
      tag: tag,
      species: draft.species,
      sex: draft.sex,
      breed: draft.breed,
      birthDate: draft.birthDate,
      birthApprox: draft.birthApprox,
      motherTag: draft.motherTag,
      isExample: draft.isExample,
      updatedAt: _f._now().toUtc(),
    );
    return id;
  }
}

class _FakeWeighings implements WeighingRepository {
  _FakeWeighings(this._f);

  final FakeFarm _f;

  @override
  Stream<List<Weighing>> watchHistory(String animalId) =>
      _f._watch(() => _f._history(animalId));

  @override
  Stream<List<Weighing>> watchDay(CalendarDate day) => _f._watch(
    () => [
      for (final a in _f._live)
        ..._f._history(a.id).where((w) => w.date == day),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
  );

  @override
  Future<String> add(String animalId, WeighingDraft draft) async {
    _checkWeight(draft.kg);
    final id = newId();
    _f._weighings[id] = Weighing(
      id: id,
      farmId: _f._farmId,
      animalId: animalId,
      date: draft.date,
      kg: draft.kg,
      kgLow: draft.kgLow,
      kgHigh: draft.kgHigh,
      source: draft.source,
      photoId: draft.photoId,
      measurements: draft.measurements,
      modelVersion: draft.modelVersion,
      createdAt: _f._now().toUtc(),
    );
    _f._changes.add(null);
    return id;
  }

  @override
  Future<void> delete(String id) async {
    _f._weighings.update(id, (w) => w.copyWith(deletedAt: _f._now().toUtc()));
    _f._changes.add(null);
  }
}

void _checkWeight(double kg) {
  if (!(kg > 0 && kg < Weighing.maxKg)) throw InvalidWeightException(kg);
}

class _FakeHay implements HayRepository {
  _FakeHay(this._f);

  final FakeFarm _f;

  @override
  Stream<HayConfig> watch() => _f._watch(() => _f._hay);

  @override
  Future<void> setDaysOnHay(int days) => _save(
    _f._hay.copyWith(daysOnHay: RangeError.checkValueInInterval(days, 0, 366)),
  );

  @override
  Future<void> setStock(double tonnes) =>
      _save(_f._hay.copyWith(stockT: _notNegative(tonnes)));

  @override
  Future<void> setNorm(AnimalGroup group, double kg) => _save(
    _f._hay.copyWith(
      norms: HayNorms.fromJson({
        ..._f._hay.norms.toJson(),
        group.code: _notNegative(kg),
      }),
    ),
  );

  double _notNegative(double value) =>
      value >= 0 ? value : throw ArgumentError.value(value);

  Future<void> _save(HayConfig hay) async {
    _f._hay = hay;
    _f._changes.add(null);
  }
}

class _FakeFarmRepository implements FarmRepository {
  _FakeFarmRepository(this._f);

  final FakeFarm _f;

  @override
  Stream<Farm> watch() => _f._watch(() => _f._farm);

  @override
  Stream<List<FarmMember>> watchMembers() => _f._watch(() => _f._members);

  @override
  Future<void> rename(String name) async {
    _f._farm = _f._farm.copyWith(name: name);
    _f._changes.add(null);
  }

  @override
  Future<void> saveSettings(FarmSettings settings) async {
    _f._farm = _f._farm.copyWith(settings: settings);
    _f._changes.add(null);
  }
}

/// A server that knows one more farm, with the code `TEST22` and the key [key].
class FakeFarmMembership implements FarmMembership {
  FakeFarmMembership(this._f);

  static const me = 'me';
  static const code = 'TEST22';
  static const key = 'ABCDEFGHJKLMNPQRSTUVWXYZ23';

  final FakeFarm _f;
  String? _userId;

  /// Set to make every request fail.
  AuthFailureKind? failure;

  /// Whether the server has this farm under another account.
  bool isTaken = false;

  /// Requests that reached the server.
  int requests = 0;

  /// Puts the farm on the server without the first screen.
  void signIn(MemberRole role) => _enter(
    _f._farm.copyWith(joinCode: _f._farm.joinCode ?? code),
    role,
    null,
  );

  void _enter(Farm farm, MemberRole role, String? name) {
    _userId = me;
    _f._farm = farm;
    _f.members = [
      FarmMember(
        farmId: farm.id,
        userId: me,
        role: role,
        displayName: name,
        createdAt: _f._now().toUtc(),
      ),
      ..._f._members.where((member) => member.userId != me),
    ];
  }

  Future<void> _request() async {
    if (failure case final kind?) throw AuthFailure(kind, 'fake');
    requests++;
  }

  /// As the server does.
  String _clean(String typed) =>
      typed.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

  Farm get _other =>
      Farm(id: 'other', name: 'Other', joinCode: code, createdAt: _f._now());

  @override
  Stream<String?> watchUserId() => _f._watch(() => _userId);

  @override
  Future<Farm?> create({required String name, String? displayName}) async {
    await _request();
    if (isTaken) return null;
    _enter(
      _f._farm.copyWith(name: name, joinCode: 'NEW234'),
      MemberRole.owner,
      displayName,
    );
    return _f._farm;
  }

  @override
  Future<Farm?> join(String code, {String? displayName}) async {
    await _request();
    if (_clean(code) != FakeFarmMembership.code) return null;
    _enter(_other, MemberRole.worker, displayName);
    return _f._farm;
  }

  @override
  Future<Farm?> restore(String key) async {
    await _request();
    if (_clean(key) != FakeFarmMembership.key) return null;
    _enter(_other, MemberRole.owner, null);
    return _f._farm;
  }

  @override
  Future<void> changeCode() async {
    await _request();
    _f._farm = _f._farm.copyWith(joinCode: 'CHANGE');
    _f._changes.add(null);
  }

  @override
  Future<void> removeMember(String userId) async {
    await changeCode();
    _f.members = _f._members.where((m) => m.userId != userId).toList();
  }

  @override
  Future<String> createRecoveryKey() async {
    await _request();
    return key;
  }
}

/// Shows the status that the test sets.
class FakeSyncService implements SyncService {
  final _changes = StreamController<void>.broadcast(sync: true);
  SyncStatus _status = const SyncStatus(phase: SyncPhase.localOnly);
  List<Op> _failed = const [];

  /// How many times a sync was asked for.
  int syncs = 0;

  set status(SyncStatus value) {
    _status = value;
    _changes.add(null);
  }

  set failed(List<Op> value) {
    _failed = value;
    _changes.add(null);
  }

  @override
  Stream<SyncStatus> watchStatus() => _watch(() => _status);

  @override
  Stream<List<Op>> watchFailed() => _watch(() => _failed);

  @override
  Future<void> syncNow() async => syncs++;

  @override
  Future<void> retryFailed() async => failed = const [];

  Stream<T> _watch<T>(T Function() read) => Stream.multi((listener) {
    listener.add(read());
    final changes = _changes.stream.listen((_) => listener.add(read()));
    listener.onCancel = changes.cancel;
  });
}

/// Returns the result that the test sets. Not supported until [supported] is
/// true, like on Android and in the browser.
class FakeLidarWeighService implements LidarWeighService {
  bool supported = false;
  LidarResult result = const LidarCancelled();
  final requests = <LidarRequest>[];

  @override
  Future<bool> isSupported() async => supported;

  @override
  Future<LidarResult> weigh(LidarRequest request) async {
    requests.add(request);
    return result;
  }
}
