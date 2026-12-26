import 'package:drift_flutter/drift_flutter.dart';

const databaseName = 'mal_esebi';

/// Finds where the herd is kept in this browser. [probe] asks the browser, up to
/// three times when it does not give an answer that can be used.
///
/// A browser that has [openedBefore] the herd can store data, whatever it says
/// now.
Future<(WasmProbeResult, WasmStorageImplementation)> findStorage(
  Future<WasmProbeResult> Function() probe, {
  required bool openedBefore,
}) async {
  for (var attempt = 1; ; attempt++) {
    final result = await probe();
    try {
      return (result, chooseStorage(result));
    } on Exception {
      if (attempt == 3) {
        if (openedBefore) throw StorageFailedException(result);
        rethrow;
      }
      await Future<void>.delayed(Duration(milliseconds: 500 * attempt));
    }
  }
}

/// Chooses a place by what [probe] has found.
///
/// Drift itself takes the best place that works right now. When its worker once
/// does not load, that is another place, and an empty herd opens instead of the
/// real one. So a new herd is kept only in the files of the browser (OPFS), and
/// IndexedDB is used only when the herd is already there.
WasmStorageImplementation chooseStorage(WasmProbeResult probe) {
  Iterable<WasmStorageImplementation> places(WebStorageApi api) =>
      // The values are declared from the best one to the worst.
      WasmStorageImplementation.values.where(
        (place) =>
            place.storageApi == api && probe.availableStorages.contains(place),
      );
  bool holdsHerd(WebStorageApi api) =>
      probe.existingDatabases.contains((api, databaseName));

  final files = places(WebStorageApi.opfs);
  if (files.isEmpty &&
      probe.missingFeatures.contains(MissingBrowserFeature.workerError)) {
    // Only the worker knows whether there are files and a herd in them.
    throw StorageFailedException(probe);
  }
  if (holdsHerd(WebStorageApi.indexedDb) && !holdsHerd(WebStorageApi.opfs)) {
    return places(WebStorageApi.indexedDb).first;
  }
  if (files.isEmpty) throw const NoStorageException();
  return files.first;
}

/// The browser has no files for the herd: it is old, or this is a private window
/// of Safari.
///
/// A private window of Chrome does have them, but only until it is closed, and
/// there is no way to tell it from a usual one.
class NoStorageException implements Exception {
  const NoStorageException();

  @override
  String toString() => 'This browser cannot store data';
}

/// The browser has not started the database this time. The herd may well be
/// there.
class StorageFailedException implements Exception {
  StorageFailedException(this._probe);

  final WasmProbeResult _probe;

  @override
  String toString() =>
      'The browser has not started the database: '
      'missing ${_names(_probe.missingFeatures)}, '
      'available ${_names(_probe.availableStorages)}';

  static String _names(Iterable<Enum> values) =>
      values.map((value) => value.name).join(', ');
}
