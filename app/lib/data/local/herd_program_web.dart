import 'dart:js_interop';

import 'package:web/web.dart';

typedef ProgramAddress = ({String worker, String sqlite3});

/// The program that opens the herd: the worker of drift and SQLite.
///
/// The page keeps a copy in its memory. When the herd has to be opened again (see
/// `HerdLink`), nobody else may have it: there is no network in a field, and the
/// service worker of an iPhone was stopped together with everything else.
class HerdProgram {
  static const _worker = 'drift_worker.js';
  static const _sqlite3 = 'sqlite3.wasm';

  ({JSArrayBuffer worker, JSArrayBuffer sqlite3})? _copy;

  Future<void> copy() async {
    if (_copy != null) return;
    final [worker, sqlite3] = await Future.wait([
      _load(_worker),
      _load(_sqlite3),
    ]);
    _copy = (worker: worker, sqlite3: sqlite3);
  }

  static Future<JSArrayBuffer> _load(String file) async {
    final response = await window.fetch(file.toJS).toDart;
    if (!response.ok) throw Exception('$file: ${response.status}');
    return response.arrayBuffer().toDart;
  }

  /// Where a worker can load the program from. Give it back with [release].
  ProgramAddress take() => switch (_copy) {
    // The browser loses these addresses too, so they are new every time.
    (:final worker, :final sqlite3) => (
      worker: _addressOf(worker, 'text/javascript'),
      sqlite3: _addressOf(sqlite3, 'application/wasm'),
    ),
    null => (worker: _worker, sqlite3: _sqlite3),
  };

  static String _addressOf(JSArrayBuffer copy, String type) =>
      URL.createObjectURL(Blob([copy].toJS, BlobPropertyBag(type: type)));

  /// Does nothing if [address] is not of a copy.
  static void release(ProgramAddress address) {
    URL.revokeObjectURL(address.worker);
    URL.revokeObjectURL(address.sqlite3);
  }
}
