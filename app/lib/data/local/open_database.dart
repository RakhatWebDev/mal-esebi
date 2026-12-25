import 'package:drift_flutter/drift_flutter.dart';

import '../schema/app_database.dart';
import 'persistent_storage.dart';

/// Opens the database of this phone or browser.
///
/// The first query throws [NoStorageException] when the browser has nowhere to
/// keep data, e.g. in a private tab.
///
/// `web/sqlite3.wasm` and `web/drift_worker.js` come from the releases of the
/// sqlite3 and drift packages and must have the versions from `pubspec.lock`.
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
