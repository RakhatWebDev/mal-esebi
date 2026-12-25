import 'package:drift_flutter/drift_flutter.dart';

import '../schema/app_database.dart';
import 'persistent_storage.dart';

/// Opens the database of this phone or browser.
///
/// The first query throws [NoStorageException] when the browser has nowhere to
/// keep data. A private window does keep it, but only until it is closed, and
/// there is no way to tell it from a usual one.
///
/// `web/sqlite3.wasm` and `web/drift_worker.js` come from the releases of the
/// sqlite3 and drift packages, see `test/data/local/web_files_test.dart`.
AppDatabase openAppDatabase() {
  return AppDatabase(
    driftDatabase(
      name: 'mal_esebi',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
        onResult: (result) {
          if (result.chosenImplementation ==
              WasmStorageImplementation.inMemory) {
            throw const NoStorageException();
          }
          requestPersistentStorage();
        },
      ),
    ),
  );
}

/// The browser would forget everything when the tab is closed.
class NoStorageException implements Exception {
  const NoStorageException();

  @override
  String toString() => 'This browser cannot store data';
}
