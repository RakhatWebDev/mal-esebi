import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/export/phone_files.dart';
import '../../data/export/spreadsheet.dart';
import '../../l10n/app_localizations.dart';
import '../animal/saving.dart';
import '../common/app_card.dart';
import '../common/toast.dart';
import '../settings/export_button.dart';
import '../settings/share_text.dart';

/// «Поделиться»: the report as a message or as a table.
class ShareReport extends ConsumerWidget {
  const ShareReport({
    super.key,
    required this.title,
    required this.text,
    required this.table,
    required this.fileName,
  });

  final String title;

  /// Not ready ones: a report of a large herd is built only when it is sent.
  final String Function() text;
  final List<List<Object?>> Function() table;

  /// Without the extension.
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
          ExportButton(
            label: l10n.shareTable,
            // Not CSV: Excel would make 412 of the tag 0412.
            make: () async => (
              name: '$fileName.xlsx',
              mimeType:
                  'application/vnd.openxmlformats-officedocument'
                  '.spreadsheetml.sheet',
              bytes: xlsxFile(table(), sheet: title),
            ),
            onDone: (outcome, _) {
              if (outcome == ShareOutcome.downloaded) {
                showToast(context, l10n.doneDownloaded);
              }
            },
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
