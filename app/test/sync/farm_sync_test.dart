import 'dart:async';
import 'dart:collection';

import 'package:app/data/local/local_farm.dart';
import 'package:app/data/repositories/animal_repository.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:app/sync/farm_sync.dart';
import 'package:app/sync/sync_api.dart';
import 'package:app/sync/sync_store.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'status_text.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  /// Runs [body] with a phone whose clock stands still between its steps.
  void onPhone(
    String what,
    void Function(_Phone phone) body, {
    bool registered = true,
  }) => test(
    what,
    () => fakeAsync((time) {
      final phone = _Phone(time);
      if (registered) phone.register();
      phone.open();
      body(phone);
      phone.close();
    }),
  );

  group('a farm that is only on this phone', () {
    onPhone(registered: false, 'is not sent', (phone) {
      phone.addAnimal('0412');
      expect(phone.status, 'localOnly 1');
      phone.wakeUps
        ..add(WakeUp.newChance)
        ..add(WakeUp.minute);
      phone.wait(const Duration(minutes: 10));
      phone.tapSend();
      expect(phone.server.requests, isEmpty);
    });

    onPhone(registered: false, 'is sent as soon as it is registered', (phone) {
      phone.addAnimal('0412');
      phone.register();
      expect(phone.server.requests, ['push 0412', 'pull 0']);
      expect(phone.status, 'saved');
    });

    onPhone(
      registered: false,
      'the call right after the registration is '
      'enough',
      (phone) {
        phone.addAnimal('0412');
        phone.registerAndSync();
        expect(phone.server.requests.take(2), ['push 0412', 'pull 0']);
        expect(phone.status, 'saved');
      },
    );
  });

  group('exchange', () {
    onPhone('starts with the app', (phone) {
      expect(phone.server.requests, ['pull 0']);
      expect(phone.status, 'saved');
    });

    onPhone('sends a change at once and then asks for news', (phone) {
      phone.server.requests.clear();
      phone.addAnimal('0412');
      expect(phone.server.requests, ['push 0412', 'pull 1']);
      expect(phone.status, 'saved');
    });

    onPhone('gets all pages', (phone) {
      phone.server
        ..requests.clear()
        ..pages.addAll([200, 400, 450]);
      phone.tapSend();
      expect(phone.server.requests, ['pull 1', 'pull 200', 'pull 400']);
    });

    onPhone('sends a new change between the pages of a long download', (phone) {
      phone.server
        ..requests.clear()
        ..pages.addAll([200, 400, 450])
        ..answersIn = const Duration(seconds: 1);
      phone
        ..tapSend()
        ..wait(const Duration(milliseconds: 1500))
        ..addAnimal('0412')
        ..wait(const Duration(seconds: 10));
      expect(phone.server.requests, [
        'pull 1',
        'pull 200',
        'push 0412',
        'pull 400',
      ]);
      expect(phone.status, 'saved');
    });

    onPhone('sends a change made after the last look at the queue', (phone) {
      var looks = 0;
      phone.store.afterLook = () async {
        // The first look comes before the request, the second one after it.
        if (++looks != 2) return;
        await phone.add(['0412']);
        await Future<void>.delayed(const Duration(milliseconds: 1));
      };
      phone
        ..tapSend()
        ..wait(const Duration(seconds: 1));
      expect(looks, greaterThan(1));
      expect(phone.server.taken, ['0412']);
      expect(phone.status, 'saved');
    });

    onPhone('one request at a time', (phone) {
      phone.server
        ..requests.clear()
        ..answersIn = const Duration(seconds: 1);
      phone
        ..addAnimal('1')
        ..addAnimal('2')
        ..wakeUps.add(WakeUp.newChance)
        ..wakeUps.add(WakeUp.minute)
        ..wait(const Duration(seconds: 10));
      expect(phone.server.requests, ['push 1', 'push 2', 'pull 1']);
      expect(phone.server.mostAtOnce, 1);
      expect(phone.status, 'saved');
    });

    onPhone('a call during an exchange starts one more after it', (phone) {
      phone.server
        ..requests.clear()
        ..answersIn = const Duration(seconds: 1);
      phone.tapSend();
      var done = false;
      unawaited(phone.sync.syncNow().then((_) => done = true));
      phone.wait(const Duration(milliseconds: 1500));
      expect(done, isFalse);
      phone.wait(const Duration(seconds: 1));
      expect(done, isTrue);
      expect(phone.server.requests, ['pull 1', 'pull 1']);
    });

    onPhone('starts again when the phone joins another farm', (phone) {
      phone.server
        ..requests.clear()
        ..answersIn = const Duration(seconds: 1);
      phone
        ..tapSend()
        ..joinFarm('other farm')
        ..wait(const Duration(seconds: 10));
      // The answer for the old farm is of no use.
      expect(phone.server.requests, ['pull 1', 'pull 0']);
      expect(phone.farmName, 'other farm');
      expect(phone.status, 'saved');
    });
  });

  group('without a network', () {
    onPhone('waits longer after each try, at most 5 minutes', (phone) {
      phone.server
        ..requests.clear()
        ..error = const _NoNetwork();
      phone.addAnimal('0412');
      expect(phone.status, 'offline 1');
      for (final pause in [5, 10, 20, 40, 80, 160, 300, 300, 300]) {
        phone.server.requests.clear();
        phone.wait(Duration(seconds: pause - 1));
        expect(phone.server.requests, isEmpty, reason: '$pause s');
        phone.wait(const Duration(seconds: 1));
        expect(phone.server.requests, ['push 0412'], reason: '$pause s');
      }
      phone.server.error = null;
      phone.wait(const Duration(minutes: 5));
      expect(phone.status, 'saved');
    });

    onPhone('the next failure starts from a short pause again', (phone) {
      phone.server.error = const _NoNetwork();
      phone
        ..addAnimal('1')
        ..wait(const Duration(minutes: 30));
      phone.server.error = null;
      phone.wait(const Duration(minutes: 5));
      expect(phone.status, 'saved');
      phone.server.error = const _NoNetwork();
      phone.addAnimal('2');
      phone.server.error = null;
      phone.wait(const Duration(seconds: 5));
      expect(phone.status, 'saved');
    });

    onPhone('new changes wait for the next try', (phone) {
      phone.server.error = const _NoNetwork();
      phone.addAnimal('1');
      phone.server.requests.clear();
      phone
        ..addAnimal('2')
        ..addAnimal('3');
      expect(phone.status, 'offline 3');
      expect(phone.server.requests, isEmpty);
    });

    onPhone('goes on at once when the network is back', (phone) {
      phone.server.error = const _NoNetwork();
      phone
        ..addAnimal('0412')
        ..wait(const Duration(minutes: 30));
      phone.server.error = null;
      phone
        ..wakeUps.add(WakeUp.newChance)
        ..settle();
      expect(phone.status, 'saved');
    });

    onPhone('a false alarm of the network makes the pauses short', (phone) {
      phone.server.error = const _NoNetwork();
      phone
        ..addAnimal('0412')
        ..wait(const Duration(minutes: 30))
        ..wakeUps.add(WakeUp.newChance)
        ..settle();
      expect(phone.status, 'offline 1');
      phone.server.error = null;
      phone.wait(const Duration(seconds: 5));
      expect(phone.status, 'saved');
    });

    onPhone('says so also when nothing waits', (phone) {
      phone.server.error = const _NoNetwork();
      phone.tapSend();
      expect(phone.status, 'offline');
      phone.server.error = null;
      phone.wait(const Duration(seconds: 5));
      expect(phone.status, 'saved');
    });

    onPhone('notices the network also when another tab of the browser has sent '
        'the changes', (phone) {
      phone.server.error = const _NoNetwork();
      phone
        ..addAnimal('0412')
        ..emptyQueue();
      expect(phone.status, 'offline');
      phone.server.error = null;
      phone.wait(const Duration(seconds: 5));
      expect(phone.status, 'saved');
    });

    onPhone('nothing is lost when the answer does not come', (phone) {
      phone.server.answerIsLost = true;
      phone.addAnimal('0412');
      expect(phone.status, 'offline 1');
      phone.server
        ..answerIsLost = false
        ..requests.clear();
      phone.wait(const Duration(seconds: 5));
      expect(phone.server.requests, ['push 0412', 'pull 1']);
      expect(phone.server.taken, ['0412']);
      expect(phone.status, 'saved');
    });
  });

  group('every minute on the screen', () {
    onPhone('brings the changes of other phones', (phone) {
      phone.server.requests.clear();
      phone.lookAtScreen(const Duration(minutes: 2));
      expect(phone.server.requests, ['pull 1', 'pull 1']);
    });

    onPhone('tries to send even when the pause is long', (phone) {
      phone.server.error = const _NoNetwork();
      phone
        ..addAnimal('0412')
        ..wait(const Duration(minutes: 30));
      phone.server.error = null;
      phone.lookAtScreen(const Duration(minutes: 1));
      expect(phone.status, 'saved');
    });
  });

  group('status', () {
    onPhone('while sending', (phone) {
      phone.server.answersIn = const Duration(seconds: 1);
      phone.statuses.clear();
      phone
        ..addAnimal('0412')
        ..wait(const Duration(seconds: 10));
      expect(phone.statuses, ['sending 1', 'saved']);
    });

    onPhone('does not blink while nothing gets through', (phone) {
      phone.server
        ..error = const _NoNetwork()
        ..answersIn = const Duration(seconds: 1);
      phone
        ..addAnimal('0412')
        ..wait(const Duration(seconds: 1));
      phone.statuses.clear();
      phone.lookAtScreen(const Duration(minutes: 10));
      expect(phone.statuses, isEmpty);
      expect(phone.status, 'offline 1');
    });

    onPhone('shows that the button works', (phone) {
      phone.server
        ..error = const _NoNetwork()
        ..answersIn = const Duration(seconds: 1);
      phone
        ..addAnimal('0412')
        ..wait(const Duration(seconds: 1));
      expect(phone.status, 'offline 1');
      phone.tapSend();
      expect(phone.status, 'sending 1');
      phone.wait(const Duration(seconds: 1));
      expect(phone.status, 'offline 1');
    });

    onPhone('shows how much is left when the network is back', (phone) {
      phone.server.error = const _NoNetwork();
      phone
        ..addAnimals(450)
        ..wait(const Duration(minutes: 30));
      phone.server
        ..error = null
        ..answersIn = const Duration(seconds: 1);
      phone.statuses.clear();
      phone.wait(const Duration(minutes: 5));
      expect(
        phone.statuses,
        containsAllInOrder(['sending 250', 'sending 50', 'saved']),
      );
      expect(phone.statuses, isNot(contains(startsWith('offline'))));
    });

    onPhone('a new listener gets the present one', (phone) {
      String? seen;
      final listening = phone.sync.watchStatus().listen(
        (status) => seen = statusText(status),
      );
      phone.settle();
      expect(seen, 'saved');
      unawaited(listening.cancel());
    });
  });

  group('refused changes', () {
    onPhone('are counted and listed, the others go on', (phone) {
      phone.server.refuses = {'2'};
      phone.addAnimals(3);
      expect(phone.server.taken, ['1', '3']);
      expect(phone.status, 'saved, failed 1');
      expect(phone.failed.map((op) => op.patch['tag']), ['2']);
      phone.server.requests.clear();
      phone.wait(const Duration(hours: 1));
      expect(phone.server.requests, isEmpty);
    });

    onPhone('go again when asked', (phone) {
      phone.server.refuses = {'0412'};
      phone.addAnimal('0412');
      phone.server.refuses = {};
      phone.tapRetry();
      expect(phone.server.taken, ['0412']);
      expect(phone.failed, isEmpty);
      expect(phone.status, 'saved');
    });
  });

  group('a person removed from the farm', () {
    onPhone('sees that the records did not leave, and the phone stops '
        'asking', (phone) {
      phone.server.error = const _NoNetwork();
      phone.addAnimals(250);
      phone.server
        ..error = null
        ..isMember = false
        ..requests.clear();
      phone.wait(const Duration(seconds: 5));
      expect(phone.server.requests, hasLength(3)); // Two parts and a pull.
      expect(phone.status, 'localOnly, failed 250');
      expect(phone.failed.map((op) => op.error).toSet(), {'forbidden'});
      expect(phone.animals, 250);
      phone.lookAtScreen(const Duration(hours: 1));
      expect(phone.server.requests, hasLength(3));
    });

    onPhone('sees that the records are only here also when nothing '
        'waited', (phone) {
      phone.addAnimal('0412');
      phone.server
        ..isMember = false
        ..requests.clear();
      phone.lookAtScreen(const Duration(hours: 1));
      expect(phone.server.requests, ['pull 1']);
      expect(phone.status, 'localOnly');
      expect(phone.animals, 1);
    });

    onPhone('a new record is refused as well', (phone) {
      phone.server.isMember = false;
      phone
        ..tapSend()
        ..addAnimal('0412');
      expect(phone.status, 'localOnly, failed 1');
    });

    onPhone('can come back', (phone) {
      phone.server.isMember = false;
      phone.addAnimal('0412');
      phone.server.isMember = true;
      phone.statuses.clear();
      phone.tapRetry();
      expect(phone.server.taken, ['0412']);
      expect(phone.statuses, containsAllInOrder(['sending 1', 'saved']));
      phone.server.requests.clear();
      phone.lookAtScreen(const Duration(minutes: 1));
      expect(phone.server.requests, ['pull 1']);
    });

    onPhone('gets the farm as soon as they join it again', (phone) {
      phone.server.isMember = false;
      phone.tapSend();
      phone.server
        ..isMember = true
        ..requests.clear();
      phone.joinAgain();
      expect(phone.server.requests, ['pull 0']);
      expect(phone.status, 'saved');
    });
  });

  onPhone('a phone that the server does not know any more keeps the '
      'records', (phone) {
    phone.server.error = const NotAMemberException();
    phone
      ..addAnimals(250)
      ..addAnimal('0412');
    expect(phone.status, 'localOnly, failed 251');
    expect(phone.failed.map((op) => op.error).toSet(), {'forbidden'});
    expect(phone.animals, 251);
    phone.server.requests.clear();
    phone.lookAtScreen(const Duration(hours: 1));
    expect(phone.server.requests, isEmpty);
  });

  group('an error in the program', () {
    onPhone('is reported and does not make an endless loop', (phone) {
      final reported = <Object>[];
      final before = FlutterError.onError;
      FlutterError.onError = (details) => reported.add(details.exception);
      phone.server
        ..requests.clear()
        ..error = StateError('bug');
      phone.addAnimal('0412');
      FlutterError.onError = before;
      expect(reported.single, isStateError);
      expect(phone.server.requests, hasLength(1));
      expect(phone.status, 'offline 1');
      phone.server.error = null;
      phone.wait(const Duration(seconds: 5));
      expect(phone.status, 'saved');
    });
  });

  test(
    'stops with the app',
    () => fakeAsync((time) {
      final phone = _Phone(time)
        ..register()
        ..open();
      phone.server.error = const _NoNetwork();
      phone.addAnimal('0412');
      phone.server.requests.clear();
      phone.close();
      time.elapse(const Duration(hours: 1));
      expect(phone.server.requests, isEmpty);
    }),
  );
}

class _NoNetwork implements Exception {
  const _NoNetwork();
}

class _Phone {
  _Phone(this._time) {
    unawaited(
      LocalFarm.open(_db, farmName: 'Ферма').then((farm) => _farm = farm),
    );
    settle();
  }

  final FakeAsync _time;
  final _db = AppDatabase(NativeDatabase.memory());
  late final LocalFarm _farm;
  late final server = _Server(_db);
  late final store = _Store(_db);
  final wakeUps = StreamController<WakeUp>();
  late final FarmSync sync = FarmSync(store, server, wakeUps: wakeUps.stream);

  /// What the badge has shown.
  final statuses = <String>[];

  /// What the badge shows now.
  String? status;
  List<Op> failed = [];
  final _watching = <StreamSubscription<void>>[];

  void open() {
    _watching.addAll([
      sync.watchStatus().listen(
        (value) => statuses.add(status = statusText(value)),
      ),
      sync.watchFailed().listen((ops) => failed = ops),
    ]);
    settle();
  }

  void close() {
    for (final watching in _watching) {
      unawaited(watching.cancel());
    }
    unawaited(sync.dispose());
    settle();
    unawaited(_db.close());
    settle();
  }

  void wait(Duration duration) => _time.elapse(duration);

  /// Lets everything happen that does not need time.
  void settle() => wait(Duration.zero);

  /// The farm gets to the server, as after «Создать ферму».
  void register() {
    _register();
    settle();
  }

  void registerAndSync() {
    unawaited(_register().then((_) => sync.syncNow()));
    settle();
  }

  Future<void> _register() => _db
      .update(_db.syncStates)
      .write(const SyncStatesCompanion(userId: Value('user')));

  void joinFarm(String name) {
    unawaited(
      _db.transaction(() async {
        await _db
            .update(_db.farms)
            .write(FarmsCompanion(id: const Value('other'), name: Value(name)));
        await _db
            .update(_db.syncStates)
            .write(
              const SyncStatesCompanion(
                farmId: Value('other'),
                serverSeq: Value(0),
              ),
            );
      }),
    );
    settle();
  }

  void joinAgain() {
    unawaited(
      _db
          .update(_db.syncStates)
          .write(const SyncStatesCompanion(serverSeq: Value(0))),
    );
    settle();
  }

  void addAnimal(String tag) {
    unawaited(add([tag]));
    settle();
  }

  void addAnimals(int count) {
    unawaited(add([for (var i = 1; i <= count; i++) '$i']));
    settle();
  }

  Future<void> add(List<String> tags) async {
    const size = AnimalRepository.maxBatch;
    for (var from = 0; from < tags.length; from += size) {
      await _farm.animals.addBatch([
        for (final tag in tags.skip(from).take(size))
          AnimalDraft(tag: tag, species: Species.cattle, sex: Sex.female),
      ]);
    }
  }

  void emptyQueue() {
    unawaited(_db.delete(_db.ops).go());
    settle();
  }

  void tapSend() {
    unawaited(sync.syncNow());
    settle();
  }

  void tapRetry() {
    unawaited(sync.retryFailed());
    settle();
  }

  /// The app stays open for [duration].
  void lookAtScreen(Duration duration) {
    for (var minute = 0; minute < duration.inMinutes; minute++) {
      wait(const Duration(minutes: 1));
      wakeUps.add(WakeUp.minute);
      settle();
    }
  }

  int get animals {
    late int count;
    unawaited(_db.animals.count().getSingle().then((n) => count = n));
    settle();
    return count;
  }

  String get farmName {
    late String name;
    unawaited(
      _db.select(_db.farms).getSingle().then((farm) => name = farm.name),
    );
    settle();
    return name;
  }
}

class _Store extends SyncStore {
  _Store(super._db);

  /// Happens before the exchange learns what the queue looked like.
  Future<void> Function()? afterLook;

  @override
  Future<List<Op>> nextBatch() async {
    final ops = await super.nextBatch();
    await afterLook?.call();
    return ops;
  }
}

/// Takes changes and says how far the farm is. The real server is tested in
/// `test/server/`.
class _Server implements SyncApi {
  _Server(this._db);

  final AppDatabase _db;

  /// `push` with the tags of new animals, `pull` with the place to start from.
  final requests = <String>[];

  /// Tags of the animals that the server has.
  final taken = <String>[];

  /// `server_seq` of the next pages. Then all answers are the last ones.
  final pages = Queue<int>();
  Object? error;
  bool isMember = true;
  Duration answersIn = Duration.zero;

  /// The server does its work, but the phone does not get the answer.
  bool answerIsLost = false;

  /// Tags that the server does not like.
  Set<String> refuses = {};

  int _now = 0;
  int mostAtOnce = 0;
  final _done = <String>{};

  @override
  Future<PushResponse> push(PushRequest request) => _answer(
    'push ${request.ops.map((op) => op.patch['tag']).join(' ')}',
    () async => PushResponse(
      results: [
        for (final op in request.ops)
          if (!isMember)
            _refuse(op, OpErrorCode.forbidden)
          else if (refuses.contains(op.patch['tag']))
            _refuse(op, OpErrorCode.invalid)
          else if (_done.add(op.opId))
            _take(op)
          else
            OpResult(opId: op.opId, outcome: OpOutcome.duplicate),
      ],
    ),
  );

  OpResult _refuse(Op op, OpErrorCode error) =>
      OpResult(opId: op.opId, outcome: OpOutcome.rejected, error: error);

  OpResult _take(Op op) {
    taken.add(op.patch['tag'] as String);
    return OpResult(opId: op.opId, outcome: OpOutcome.applied);
  }

  @override
  Future<PullResponse> pull(PullRequest request) =>
      _answer('pull ${request.since}', () async {
        if (!isMember) throw const NotAMemberException();
        final seq = pages.isEmpty
            ? (request.since == 0 ? 1 : request.since)
            : pages.removeFirst();
        final farm = await _db.select(_db.farms).getSingle();
        return PullResponse(
          serverSeq: seq,
          hasMore: pages.isNotEmpty,
          farm: farm,
          members: const [],
          animals: const [],
          weighings: const [],
          photos: const [],
        );
      });

  Future<T> _answer<T>(String request, Future<T> Function() answer) async {
    requests.add(request);
    _now++;
    if (_now > mostAtOnce) mostAtOnce = _now;
    try {
      if (answersIn > Duration.zero) await Future<void>.delayed(answersIn);
      if (error case final error?) throw error;
      final response = await answer();
      if (answerIsLost) throw const _NoNetwork();
      return response;
    } finally {
      _now--;
    }
  }
}
