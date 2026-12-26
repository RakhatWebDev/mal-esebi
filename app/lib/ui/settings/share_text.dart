import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the share sheet of the phone. An iPad shows it next to [origin].
typedef ShareText = Future<void> Function(String text, {required Rect origin});

final shareTextProvider = Provider<ShareText>(
  (ref) =>
      (text, {required origin}) => SharePlus.instance.share(
        ShareParams(text: text, sharePositionOrigin: origin),
      ),
);
