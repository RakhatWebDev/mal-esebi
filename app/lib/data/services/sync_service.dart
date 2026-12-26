import '../../domain/models/models.dart';

/// Sends saved changes to the server and brings changes of other phones.
abstract interface class SyncService {
  /// For the badge in the header.
  Stream<SyncStatus> watchStatus();

  /// Starts a sync now. Never throws: the outcome is in [watchStatus].
  Future<void> syncNow();

  /// Changes that the server refused.
  Stream<List<Op>> watchFailed();

  /// Queues the refused changes again.
  Future<void> retryFailed();
}

enum SyncPhase {
  /// The farm is not on the server yet: data is only on this phone.
  localOnly,

  /// The server does not let this person into the farm any more, because the
  /// owner has removed them. The records stay on this phone.
  removed,

  /// Everything is on the server.
  saved,

  /// No network, changes wait.
  offline,
  sending,
}

class SyncStatus {
  const SyncStatus({required this.phase, this.pending = 0, this.failed = 0});

  final SyncPhase phase;

  /// Changes that are not on the server yet.
  final int pending;

  /// Changes that the server refused. Shown instead of [phase] when not 0.
  final int failed;

  @override
  bool operator ==(Object other) =>
      other is SyncStatus &&
      other.phase == phase &&
      other.pending == pending &&
      other.failed == failed;

  @override
  int get hashCode => Object.hash(phase, pending, failed);
}
