import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart';

import 'phone_files.dart';

/// The home screen version on an iPhone has no downloads, so «Поделиться» comes
/// first. Chrome shares only some types of files and refuses the others.
Future<ShareOutcome> shareFile({
  required String name,
  required String mimeType,
  required Uint8List bytes,
}) async {
  final file = File([bytes.toJS].toJS, name, FilePropertyBag(type: mimeType));
  final data = ShareData(files: [file].toJS);
  final navigator = window.navigator;
  if (navigator.has('canShare') && navigator.canShare(data)) {
    if (navigator.has('userActivation') && !navigator.userActivation.isActive) {
      return ShareOutcome.needsTap;
    }
    try {
      await navigator.share(data).toDart;
      return ShareOutcome.shared;
    } on Object catch (error) {
      final reason = error as JSObject;
      if (reason.isA<DOMException>() &&
          _notShared.contains((reason as DOMException).name)) {
        return ShareOutcome.cancelled;
      }
    }
  }
  _download(file, name);
  return ShareOutcome.downloaded;
}

/// «Поделиться» was closed, or is still open after an earlier tap.
const _notShared = {'AbortError', 'InvalidStateError'};

void _download(File file, String name) {
  final address = URL.createObjectURL(file);
  HTMLAnchorElement()
    ..href = address
    ..download = name
    ..click();
  // The browser reads the file after the click, there is no event for the end.
  Timer(const Duration(minutes: 1), () => URL.revokeObjectURL(address));
}
