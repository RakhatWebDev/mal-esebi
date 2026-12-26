import 'dart:typed_data';

import 'package:share_plus/share_plus.dart';

import 'phone_files.dart';

Future<ShareOutcome> shareFile({
  required String name,
  required String mimeType,
  required Uint8List bytes,
}) async {
  final result = await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, mimeType: mimeType)],
      fileNameOverrides: [name],
    ),
  );
  return result.status == ShareResultStatus.dismissed
      ? ShareOutcome.cancelled
      : ShareOutcome.shared;
}
