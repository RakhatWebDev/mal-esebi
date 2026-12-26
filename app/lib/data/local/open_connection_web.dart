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
  final connection = await probe.open(storage, databaseName);
  requestPersistentStorage();
  preferences.setBool(_openedKey, true).ignore();
  return connection;
}
