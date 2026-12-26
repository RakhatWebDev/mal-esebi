import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'share_file_app.dart' if (dart.library.js_interop) 'share_file_web.dart';

final phoneFilesProvider = Provider<PhoneFiles>((ref) => const PhoneFiles());

/// Moves files between this app and other apps of the phone.
class PhoneFiles {
  const PhoneFiles();

  /// Opens «Поделиться» with a new file. A browser that cannot share such a
  /// file puts it in the downloads.
  Future<ShareOutcome> share({
    required String name,
    required String mimeType,
    required Uint8List bytes,
  }) => shareFile(name: name, mimeType: mimeType, bytes: bytes);

  /// Asks the person for a file. Null when nothing was chosen.
  ///
  /// Any file can be chosen: messengers often forget the type of a file, and
  /// the phone would not let the person choose a file of an unknown type.
  Future<Uint8List?> choose() async => (await openFile())?.readAsBytes();
}

enum ShareOutcome {
  /// An app was chosen in «Поделиться». Whether it sent the file is not known.
  shared,

  /// The browser cannot share such a file and put it in the downloads.
  downloaded,

  /// The person closed «Поделиться».
  cancelled,

  /// Making the file took so long that the browser forgot the tap that asked
  /// for it. Share it again right in the handler of a new tap.
  needsTap,
}
