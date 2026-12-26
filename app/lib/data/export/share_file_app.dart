import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'phone_files.dart';

Future<ShareOutcome> shareFile({
  required String name,
  required String mimeType,
  required Uint8List bytes,
}) async {
  final folder = Directory('${(await getTemporaryDirectory()).path}/export');
  // The file is needed until the person has sent it, and nothing tells when
  // that is. So the next one takes its place.
  if (folder.existsSync()) await folder.delete(recursive: true);
  await folder.create();
  final file = await File('${folder.path}/$name').writeAsBytes(bytes);
  final result = await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path, mimeType: mimeType)]),
  );
  // «Unavailable» is the answer to the first of two taps in a row.
  return result.status == ShareResultStatus.success
      ? ShareOutcome.shared
      : ShareOutcome.cancelled;
}
