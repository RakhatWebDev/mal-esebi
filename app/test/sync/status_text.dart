import 'package:app/data/services/sync_service.dart';

/// A status that a failed test can show, e.g. `offline 3` or
/// `saved, failed 1`.
String statusText(SyncStatus status) => [
  status.phase.name,
  if (status.pending > 0) ' ${status.pending}',
  if (status.failed > 0) ', failed ${status.failed}',
].join();
