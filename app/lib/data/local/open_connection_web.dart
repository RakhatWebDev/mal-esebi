import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'browser_storage.dart';
import 'persistent_storage.dart';

const _openedKey = 'herd_opened';

/// `web/sqlite3.wasm` and `web/drift_worker.js` come from the releases of the
/// sqlite3 and drift packages, see `test/data/local/web_files_test.dart`.
QueryExecutor openConnection() => DatabaseConnection.delayed(Future(_open));

Future<DatabaseConnection> _open() async {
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
  final connection = (await probe.open(
    storage,
    databaseName,
  )).interceptWith(_EndsFailedTransactions());
  requestPersistentStorage();
  preferences.setBool(_openedKey, true).ignore();
  return connection;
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
