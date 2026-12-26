import '../../domain/models/models.dart';
import 'sync_service.dart';

/// Stands in until the exchange between phones is ready: everything stays on
/// this phone.
class LocalOnlySyncService implements SyncService {
  const LocalOnlySyncService();

  @override
  Stream<SyncStatus> watchStatus() =>
      Stream.value(const SyncStatus(phase: SyncPhase.localOnly));

  @override
  Future<void> syncNow() async {}

  @override
  Stream<List<Op>> watchFailed() => Stream.value(const []);

  @override
  Future<void> retryFailed() async {}
}
