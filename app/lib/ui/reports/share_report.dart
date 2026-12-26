import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../l10n/app_localizations.dart';
import '../animal/saving.dart';
import '../common/app_card.dart';
import '../settings/share_text.dart';

/// Opens the share sheet with a table. A browser that cannot share files
/// downloads it instead. An iPad shows the sheet next to [origin].
typedef ShareTable = Future<void> Function(
  Uint8List csv,
  String name, {
  required Rect origin,
});

final shareTableProvider = Provider<ShareTable>(
  (ref) =>
      (csv, name, {required origin}) => SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(csv, mimeType: 'text/csv', name: name)],
          fileNameOverrides: [name],
          sharePositionOrigin: origin,
        ),
      ),
);

/// [rows] as a file that Excel opens in columns: with a mark that the text is
/// in UTF-8 and with semicolons, as in Russian and Kazakh settings.
Uint8List toCsv(List<List<String>> rows) {
  String cell(String text) =>
      _special.hasMatch(text) ? '"${text.replaceAll('"', '""')}"' : text;
  final text = [for (final row in rows) '${row.map(cell).join(';')}\r\n'];
  return utf8.encode('\uFEFF${text.join()}');
}

final _special = RegExp('[;"\r\n]');

/// «Поделиться»: the report as a message or as a table.
class ShareReport extends ConsumerWidget {
  const ShareReport({
    super.key,
    required this.text,
    required this.table,
    required this.fileName,
  });

  /// Not ready ones: a report of a large herd is built only when it is sent.
  final String Function() text;
  final List<List<String>> Function() table;
  final String fileName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(l10n.share, style: Theme.of(context).textTheme.titleMedium),
          _Button(
            l10n.shareText,
            (origin) => ref.read(shareTextProvider)(text(), origin: origin),
          ),
          _Button(
            l10n.shareTable,
            (origin) => ref.read(shareTableProvider)(
              toCsv(table()),
              fileName,
              origin: origin,
            ),
          ),
        ],
      ),
    );
  }
}

class _Button extends StatefulWidget {
  const _Button(this.name, this.share);

  final String name;
  final Future<void> Function(Rect origin) share;

  @override
  State<_Button> createState() => _ButtonState();
}

class _ButtonState extends State<_Button> with Saving {
  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: () => save(() {
      final box = context.findRenderObject()! as RenderBox;
      return widget.share(box.localToGlobal(Offset.zero) & box.size);
    }),
    child: Text(widget.name, textAlign: TextAlign.center),
  );
}
