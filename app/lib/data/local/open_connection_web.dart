import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web/web.dart';

import 'browser_storage.dart';
import 'herd_link_web.dart';
import 'herd_program_web.dart';
import 'persistent_storage.dart';

const _openedKey = 'herd_opened';

final _program = HerdProgram();

/// `web/sqlite3.wasm` and `web/drift_worker.js` come from the releases of the
/// sqlite3 and drift packages, see `test/data/local/web_files_test.dart`.
QueryExecutor openConnection() => DatabaseConnection.delayed(
  Future(() async {
    final (connection, link) = await _open();
    return connection.withExecutor(_Herd(connection.executor, link));
  }),
);

/// Opens the herd with a new worker.
Future<(DatabaseConnection, HerdLink)> _open({Duration? limit}) async {
  await _untilSeen();

  // Drift asks a shared worker first and waits for its answer without an end.
  // Safari starts that worker slowly, and a herd in files does not need it.
  globalContext.delete('SharedWorker'.toJS);

  final preferences = SharedPreferencesAsync();
  final openedBefore = await preferences
      .getBool(_openedKey)
      .then((opened) => opened ?? false)
      // A browser that blocks storage throws here.
      .catchError((_) => false);
  final link = HerdLink(_program.take(), limit: limit);
  final connection = await link.keep(() async {
    final (probe, storage) = await findStorage(
      () => WasmDatabase.probe(
        sqlite3Uri: Uri.parse(link.program.sqlite3),
        driftWorkerUri: Uri.parse(link.program.worker),
        databaseName: databaseName,
      ),
      openedBefore: openedBefore,
    );
    if (storage.storageApi == WebStorageApi.opfs) await link.watchFiles();
    return probe.open(storage, databaseName);
  });
  requestPersistentStorage();
  preferences.setBool(_openedKey, true).ignore();
  _program.copy().ignore();
  return (
    connection.withExecutor(
      connection.executor.interceptWith(_EndsFailedTransactions()),
    ),
    link,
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

/// The herd while the app is open.
///
/// One tab at a time may use the files, and the others wait for its lock. iOS
/// puts a hidden tab to sleep, and if that tab has the lock, nothing is read or
/// saved in the others until somebody opens it again. So a tab that nobody sees
/// does not read, it would do that after every change in another one. Saving
/// never waits: whoever has saved a weight may lock the phone at once.
///
/// When the link to the herd is lost, the herd is opened again, and what a person
/// has typed stays on the screen.
class _Herd extends QueryExecutor {
  /// To open the herd again takes a second or two.
  static const _limit = Duration(seconds: 15);

  _Herd(this._executor, this._link) {
    // Whoever still waits for an answer has to know that it will not come.
    void check(Object _) {
      if (!document.hidden) ensureOpen(_user).ignore();
    }

    _visibilityChange.forTarget(document).listen(check);
    // The files may be lost while somebody is saving, with the app open.
    Timer.periodic(const Duration(seconds: 2), check);
  }

  QueryExecutor _executor;
  HerdLink _link;
  bool _isOpen = false;
  Future<void>? _checking;
  late QueryExecutorUser _user;

  @override
  SqlDialect get dialect => _executor.dialect;

  /// Drift asks for this before everything it does. The executor would take the
  /// lock every time, even if the database is open.
  @override
  Future<bool> ensureOpen(QueryExecutorUser user) async {
    _user = user;
    // Drift cancels a reading that is out of date, by its zone. Others may wait
    // for the same check, so it runs outside of that zone.
    await (_checking ??= Zone.root
        .run(_check)
        .whenComplete(() => _checking = null));
    return true;
  }

  Future<void> _check() async {
    if (await _link.isLost) {
      _link.close();
      // Everybody who waits for an answer gets an error.
      _executor.close().ignore();
      final (connection, link) = await _open(limit: _limit);
      _executor = connection.executor;
      _link = link;
      _isOpen = false;
    }
    _isOpen = _isOpen || await _link.answer(_executor.ensureOpen(_user));
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
    String statement,
    List<Object?> args,
  ) async {
    if (document.hidden) {
      await _untilSeen();
      await ensureOpen(_user);
    }
    return _executor.runSelect(statement, args);
  }

  @override
  Future<int> runInsert(String statement, List<Object?> args) =>
      _executor.runInsert(statement, args);

  @override
  Future<int> runUpdate(String statement, List<Object?> args) =>
      _executor.runUpdate(statement, args);

  @override
  Future<int> runDelete(String statement, List<Object?> args) =>
      _executor.runDelete(statement, args);

  @override
  Future<void> runCustom(String statement, [List<Object?>? args]) =>
      _executor.runCustom(statement, args);

  @override
  Future<void> runBatched(BatchedStatements statements) =>
      _executor.runBatched(statements);

  @override
  TransactionExecutor beginTransaction() => _executor.beginTransaction();

  @override
  QueryExecutor beginExclusive() => _executor.beginExclusive();

  @override
  Future<void> close() => _executor.close();
}

// `document.onVisibilityChange` listens to the name from before the standard.
const _visibilityChange = EventStreamProvider<Event>('visibilitychange');

Future<void> _untilSeen() async {
  while (document.hidden) {
    await _visibilityChange.forTarget(document).first;
  }
}
