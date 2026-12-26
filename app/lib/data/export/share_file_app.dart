import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'phone_files.dart';

/// Until «Поделиться» is closed, its file must stay, and Android cannot tell the
/// answers of two of them apart.
bool _isOpen = false;

Future<ShareOutcome> shareFile({
  required String name,
  required String mimeType,
  required Uint8List bytes,
}) async {
  if (_isOpen) return ShareOutcome.cancelled;
  _isOpen = true;
  try {
    final folder = Directory('${(await getTemporaryDirectory()).path}/export');
    // The file is needed until the person has sent it, and nothing tells when
    // that is. So the next one takes its place.
    if (folder.existsSync()) await folder.delete(recursive: true);
    await folder.create();
    final file = await File('${folder.path}/$name').writeAsBytes(bytes);
    final result = await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path, mimeType: mimeType)]),
    );
    // «Unavailable» is the answer when something else was shared meanwhile.
    return result.status == ShareResultStatus.success
        ? ShareOutcome.shared
        : ShareOutcome.cancelled;
  } finally {
    _isOpen = false;
  }
}
