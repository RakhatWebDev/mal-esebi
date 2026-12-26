import 'package:app/data/local/browser_storage.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

const _here = (WebStorageApi.opfs, 'mal_esebi');
const _inIndexedDb = (WebStorageApi.indexedDb, 'mal_esebi');

void main() {
  /// What a usual start finds: the browser can do everything.
  _Probe usual({List<ExistingDatabase> existing = const []}) => _Probe(const [
    WasmStorageImplementation.inMemory,
    WasmStorageImplementation.sharedIndexedDb,
    WasmStorageImplementation.opfsLocks,
    WasmStorageImplementation.unsafeIndexedDb,
  ], existing: existing);

  /// The worker of the database has not loaded, and nobody knows what is in the
  /// files.
  _Probe withoutWorker({List<ExistingDatabase> existing = const []}) => _Probe(
    const [
      WasmStorageImplementation.inMemory,
      WasmStorageImplementation.sharedIndexedDb,
    ],
    existing: existing,
    missing: const {MissingBrowserFeature.workerError},
  );

  /// The worker works, but the browser gives it no files. A private window of
  /// Safari does this.
  _Probe withoutFiles({List<ExistingDatabase> existing = const []}) =>
      _Probe(const [
        WasmStorageImplementation.inMemory,
        WasmStorageImplementation.sharedIndexedDb,
        WasmStorageImplementation.unsafeIndexedDb,
      ], existing: existing);

  test('keeps a new herd in files', () {
    expect(chooseStorage(usual()), WasmStorageImplementation.opfsLocks);
  });

  test('opens the herd that is in files', () {
    expect(
      chooseStorage(usual(existing: [_here])),
      WasmStorageImplementation.opfsLocks,
    );
  });

  test('starts no empty herd elsewhere when the worker fails once', () {
    expect(
      () => chooseStorage(withoutWorker()),
      throwsA(isA<StorageFailedException>()),
    );
  });

  test('starts no herd in a browser that has no files', () {
    expect(
      () => chooseStorage(withoutFiles()),
      throwsA(isA<NoStorageException>()),
    );
  });

  test('goes on with a herd that is already in IndexedDB', () {
    expect(
      chooseStorage(usual(existing: [_inIndexedDb])),
      WasmStorageImplementation.sharedIndexedDb,
    );
    expect(
      chooseStorage(withoutFiles(existing: [_inIndexedDb])),
      WasmStorageImplementation.sharedIndexedDb,
    );
  });

  test('takes the herd in files when an empty one is left in IndexedDB', () {
    expect(
      chooseStorage(usual(existing: [_inIndexedDb, _here])),
      WasmStorageImplementation.opfsLocks,
    );
  });

  test('does not guess from IndexedDB when the worker fails', () {
    // Both may be there, and only the worker could tell.
    expect(
      () => chooseStorage(withoutWorker(existing: [_inIndexedDb])),
      throwsA(isA<StorageFailedException>()),
    );
  });

  test('does not look at databases with other names', () {
    expect(
      chooseStorage(usual(existing: [(WebStorageApi.indexedDb, 'other')])),
      WasmStorageImplementation.opfsLocks,
    );
  });

  group('a start', () {
    /// Answers with [probes] in turn and says which one was taken.
    Future<WasmProbeResult> start(
      List<WasmProbeResult> probes, {
      bool openedBefore = false,
    }) async {
      final left = [...probes];
      final (probe, _) = await findStorage(
        () async => left.removeAt(0),
        openedBefore: openedBefore,
      );
      expect(left, isEmpty);
      return probe;
    }

    test('asks the browser again when the worker fails once', () {
      fakeAsync((time) {
        final second = usual(existing: [_here]);
        expect(start([withoutWorker(), second]), completion(same(second)));
        time.elapse(const Duration(seconds: 5));
      });
    });

    test('gives up after the third time', () {
      fakeAsync((time) {
        expect(
          start([withoutWorker(), withoutWorker(), withoutWorker()]),
          throwsA(isA<StorageFailedException>()),
        );
        time.elapse(const Duration(seconds: 5));
      });
    });

    test('asks again when the browser gives no files once', () {
      fakeAsync((time) {
        final second = usual(existing: [_here]);
        expect(start([withoutFiles(), second]), completion(same(second)));
        time.elapse(const Duration(seconds: 5));
      });
    });

    test('does not call a browser that has opened the herd a wrong one', () {
      fakeAsync((time) {
        final probes = [withoutFiles(), withoutFiles(), withoutFiles()];
        expect(start(probes), throwsA(isA<NoStorageException>()));
        expect(
          start(probes, openedBefore: true),
          throwsA(isA<StorageFailedException>()),
        );
        time.elapse(const Duration(seconds: 5));
      });
    });
  });

  test('the error tells what the browser could do', () {
    expect(
      () => chooseStorage(withoutWorker()),
      throwsA(
        predicate(
          (error) => '$error'.contains('workerError'),
          'mentions workerError',
        ),
      ),
    );
  });
}

class _Probe implements WasmProbeResult {
  _Probe(
    this.availableStorages, {
    required List<ExistingDatabase> existing,
    Set<MissingBrowserFeature> missing = const {},
  }) : existingDatabases = existing,
       missingFeatures = missing;

  @override
  final List<WasmStorageImplementation> availableStorages;

  @override
  final List<ExistingDatabase> existingDatabases;

  @override
  final Set<MissingBrowserFeature> missingFeatures;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
