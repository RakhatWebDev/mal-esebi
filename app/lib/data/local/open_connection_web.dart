import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web/web.dart';

import 'browser_storage.dart';
import 'persistent_storage.dart';

const _openedKey = 'herd_opened';

/// `web/sqlite3.wasm` and `web/drift_worker.js` come from the releases of the
/// sqlite3 and drift packages, see `test/data/local/web_files_test.dart`.
QueryExecutor openConnection() => DatabaseConnection.delayed(Future(_open));

Future<DatabaseConnection> _open() async {
  await _untilSeen();

  // Drift asks a shared worker first and waits for its answer without an end.
  // Safari starts that worker slowly, and a herd in files does not need it.
  globalContext.delete('SharedWorker'.toJS);

  final preferences = SharedPreferencesAsync();
  final (probe, storage) = await findStorage(
    () => WasmDatabase.probe(
      sqlite3Uri: Uri.parse('sqlite3.wasm'),
      driftWorkerUri: Uri.parse('drift_worker.js'),
      databaseName: databaseName,
    ),
    openedBefore: await preferences
        .getBool(_openedKey)
        .then((opened) => opened ?? false)
        // A browser that blocks storage throws here.
        .catchError((_) => false),
  );
  final connection = await probe.open(storage, databaseName);
  requestPersistentStorage();
  preferences.setBool(_openedKey, true).ignore();
  return connection.withExecutor(
    connection.executor
        .interceptWith(_EndsFailedTransactions())
        // Not sticky, so that a transaction never waits: whoever has saved a
        // weight may lock the phone at once.
        .interceptWith(_ReadWhenSeen(), sticky: false),
  );
}

/// Ends a transaction that could not begin.
///
/// Drift does not, and keeps the lock that stops two tabs from using the herd at
/// once. After that nothing is read or saved any more, and without an error,
/// until the app is closed.
class _EndsFailedTransactions extends QueryInterceptor {
  @override
  Future<bool> ensureOpen(
    QueryExecutor executor,
    QueryExecutorUser user,
  ) async {
    try {
      return await executor.ensureOpen(user);
    } catch (_) {
      if (executor is TransactionExecutor) {
        // Fails too, because there is nothing to roll back.
        await executor.rollback().onError((_, _) {});
      }
      rethrow;
    }
  }
}

/// Keeps a tab that nobody sees away from the herd.
///
/// One tab at a time may use the files, and the others wait for its lock. iOS
/// puts a hidden tab to sleep, and if that tab has the lock, nothing is read or
/// saved in the others until somebody opens it again. Without this a hidden tab
/// would read the herd after every change in another one.
class _ReadWhenSeen extends QueryInterceptor {
  bool _isOpen = false;

  /// Drift asks for this before everything it does, and takes the lock again
  /// even if the database is open.
  @override
  Future<bool> ensureOpen(
    QueryExecutor executor,
    QueryExecutorUser user,
  ) async => _isOpen = _isOpen || await executor.ensureOpen(user);

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    await _untilSeen();
    return executor.runSelect(statement, args);
  }
}

// `document.onVisibilityChange` listens to the name from before the standard.
const _visibilityChange = EventStreamProvider<Event>('visibilitychange');

Future<void> _untilSeen() async {
  while (document.hidden) {
    await _visibilityChange.forTarget(document).first;
  }
}
