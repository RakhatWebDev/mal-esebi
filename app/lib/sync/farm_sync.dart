import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/services/sync_service.dart';
import '../domain/models/models.dart';
import 'sync_api.dart';
import 'sync_store.dart';

/// What makes [FarmSync] try, besides changes on this phone.
enum WakeUp {
  /// The app was opened or the network is back, so the last failure says
  /// nothing about now.
  newChance,

  /// One more minute on the screen.
  minute,
}

/// Keeps the farm on this phone and on the server the same, see
/// `contracts/README.md`.
///
/// Works from the moment it is created until [dispose].
class FarmSync implements SyncService {
  FarmSync(this._store, this._api, {required Stream<WakeUp> wakeUps}) {
    _watching = [
      _store.watchQueue().listen(_onQueue),
      wakeUps.listen(_onWakeUp),
    ];
  }

  static const _firstPause = Duration(seconds: 5);
  static const _longestPause = Duration(minutes: 5);

  final SyncStore _store;
  final SyncApi _api;
  late final List<StreamSubscription<void>> _watching;
  final _statuses = StreamController<SyncStatus>.broadcast();
  SyncStatus? _status;
  SyncQueue? _queue;

  /// The farm, the person and the last row they got, when there is no news
  /// after it. Null when it is time to ask.
  (String, String?, int)? _upToDate;

  Future<void>? _running;
  Timer? _retry;
  Duration _pause = _firstPause;

  /// Somebody asked for one more exchange after the present one.
  bool _again = false;

  /// The queue or the farm has changed during the present exchange.
  bool _changed = false;

  /// The last try has failed.
  bool _offline = false;

  /// The person is not in the farm any more.
  bool _refused = false;
  bool _closed = false;

  @override
  Stream<SyncStatus> watchStatus() => Stream.multi((listener) {
    if (_status case final status?) listener.add(status);
    final changes = _statuses.stream.listen(listener.add);
    listener.onCancel = changes.cancel;
  });

  @override
  Stream<List<Op>> watchFailed() => _store.watchFailed();

  @override
  Future<void> syncNow() {
    _forgetFailures();
    // The present exchange may be past the change that the caller has made.
    _again = _running != null;
    _upToDate = null;
    return _start();
  }

  @override
  Future<void> retryFailed() async {
    await _store.queueFailedAgain();
    await syncNow();
  }

  Future<void> dispose() async {
    _closed = true;
    _retry?.cancel();
    for (final watching in _watching) {
      await watching.cancel();
    }
    await _running;
  }

  void _onQueue(SyncQueue queue) {
    _queue = queue;
    _showStatus();
    _changed = true;
    // Without a network a change waits for the next try.
    if (_retry == null) _start();
  }

  void _onWakeUp(WakeUp wakeUp) {
    if (_refused) return;
    if (wakeUp == WakeUp.newChance) _forgetFailures();
    _upToDate = null;
    _start();
  }

  void _forgetFailures({bool refused = false}) {
    _pause = _firstPause;
    _offline = false;
    _refused = refused;
    _showStatus();
  }

  /// One exchange at a time.
  Future<void> _start() => _running ??= _run();

  Future<void> _run() async {
    _retry?.cancel();
    _retry = null;
    do {
      if (_again) _upToDate = null;
      _again = _changed = false;
      await _try();
    } while (!_closed && (_again || _changed && !_offline));
    _running = null;
    if (_closed || !_offline) return;
    _retry = Timer(_pause, _start);
    _pause *= 2;
    if (_pause > _longestPause) _pause = _longestPause;
  }

  Future<void> _try() async {
    try {
      await _exchange();
    } catch (error, stack) {
      if (error is! Exception && !_closed) {
        FlutterError.reportError(
          FlutterErrorDetails(exception: error, stack: stack, library: 'sync'),
        );
      }
      _offline = true;
      // The next try has to find out whether the server answers.
      _upToDate = null;
      _showStatus();
    }
  }

  /// Sends what waits and brings what is new, until there is nothing of both.
  /// Makes no request when there is nothing to do.
  Future<void> _exchange() async {
    while (!_closed) {
      // The person can join another farm at any moment.
      final phone = await _store.phone();
      if (phone.userId == null) return;
      final ops = await _store.nextBatch();
      try {
        if (ops.isNotEmpty) {
          final answer = await _api.push(
            PushRequest(farmId: phone.farmId, ops: ops),
          );
          await _store.saveResults(ops, answer.results);
          _upToDate = null;
        } else if (_upToDate != (phone.farmId, phone.userId, phone.serverSeq)) {
          final page = await _api.pull(
            PullRequest(farmId: phone.farmId, since: phone.serverSeq),
          );
          if (await _store.savePage(phone, page) && !page.hasMore) {
            _upToDate = (phone.farmId, phone.userId, page.serverSeq);
          }
        } else {
          return;
        }
        _forgetFailures();
      } on NotAMemberException {
        if (await _store.refuseAll(phone)) {
          _forgetFailures(refused: true);
          _upToDate = (phone.farmId, phone.userId, phone.serverSeq);
          return;
        }
      }
    }
  }

  void _showStatus() {
    final queue = _queue;
    if (queue == null) return;
    final status = SyncStatus(
      phase: switch (queue) {
        SyncQueue(userId: null) => SyncPhase.localOnly,
        _ when _refused => SyncPhase.localOnly,
        _ when _offline => SyncPhase.offline,
        SyncQueue(pending: > 0) => SyncPhase.sending,
        _ => SyncPhase.saved,
      },
      pending: queue.pending,
      failed: queue.failed,
    );
    if (status == _status) return;
    _status = status;
    _statuses.add(status);
  }
}
