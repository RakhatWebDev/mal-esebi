import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart';

import 'herd_program_web.dart';

/// What a page has from the browser while the herd is open: the worker, the
/// channel to it and the files.
///
/// When an iPhone is short of memory, it stops the process of the browser that
/// opens files and carries the messages of channels, mostly while nobody looks at
/// the app. The page stays, but the next process knows nothing about it. iOS 27
/// then loses all messages without an error, and iOS 26 takes the page down when a
/// message comes while a channel from before is open. After [close] everything
/// can be opened again.
///
/// https://bugs.webkit.org/show_bug.cgi?id=327470 and
/// https://bugs.webkit.org/show_bug.cgi?id=319881
class HerdLink {
  HerdLink(this.program, {this.limit});

  final ProgramAddress program;

  /// How long to wait for an [answer]. When everything is lost while the herd is
  /// being opened, no answer comes at all.
  final Duration? limit;

  final _workers = <Worker>[];
  final _channels = <MessageChannel>[];
  FileSystemDirectoryHandle? _root;
  bool _isClosed = false;

  /// Runs [open] and keeps the workers and the channels that it makes. Drift does
  /// not give them out.
  Future<T> keep<T>(Future<T> Function() open) async {
    final worker = globalContext['Worker']! as JSObject;
    final channel = globalContext['MessageChannel']! as JSObject;
    globalContext['Worker'] = _watched(worker, (made, args) {
      // The scanner of tags may start its own one at the same time.
      if ((args.first! as JSString).toDart == program.worker) {
        _workers.add(made as Worker);
      }
    });
    globalContext['MessageChannel'] = _watched(
      channel,
      (made, _) => _channels.add(made as MessageChannel),
    );
    try {
      return await answer(open());
    } finally {
      globalContext['Worker'] = worker;
      globalContext['MessageChannel'] = channel;
    }
  }

  /// Waits for [question]. When it fails, everything is closed: the worker would
  /// say the same for ever.
  Future<T> answer<T>(Future<T> question) async {
    try {
      final limit = this.limit;
      return await (limit == null ? question : question.timeout(limit));
    } catch (_) {
      close();
      rethrow;
    }
  }

  /// Call it before the files are opened, so that they cannot be lost unnoticed.
  Future<void> watchFiles() async =>
      _root = await window.navigator.storage.getDirectory().toDart;

  /// The folder is lost together with the rest. A look at it takes less than a
  /// millisecond.
  Future<bool> get isLost async {
    if (_isClosed) return true;
    try {
      await _root?.getDirectoryHandle('drift_db').toDart;
      return false;
    } catch (error) {
      // A new herd has no folder yet.
      return (error as DOMException).name != 'NotFoundError';
    }
  }

  /// Drift would say goodbye to the worker first, and iOS 26 does not survive
  /// that message either.
  void close() {
    _isClosed = true;
    for (final worker in _workers) {
      worker.terminate();
    }
    for (final channel in _channels) {
      channel.port1.close();
    }
    HerdProgram.release(program);
  }
}

/// The class [original] of the browser, but [onMade] gets every new object.
JSObject _watched(
  JSObject original,
  void Function(JSObject made, List<JSAny?> args) onMade,
) => _Proxy(
  original,
  _Handler(
    construct: ((JSFunction original, JSArray<JSAny?> args) {
      final made = original.callAsConstructorVarArgs<JSObject>(args.toDart);
      onMade(made, args.toDart);
      return made;
    }).toJS,
  ),
);

@JS('Proxy')
extension type _Proxy._(JSObject _) implements JSObject {
  external _Proxy(JSObject target, _Handler handler);
}

extension type _Handler._(JSObject _) implements JSObject {
  external _Handler({JSFunction construct});
}
