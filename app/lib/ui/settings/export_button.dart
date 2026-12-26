import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/export/phone_files.dart';
import '../../l10n/app_localizations.dart';
import '../common/clock.dart';
import '../common/toast.dart';

typedef ExportFile = ({String name, String mimeType, Uint8List bytes});

/// Whether some button is making its file. The others wait: a second file would
/// open its «Поделиться» over the first one and take its place on the phone, and
/// Android would mix up which of the two was sent.
final _busyProvider = NotifierProvider<_Busy, bool>(_Busy.new);

class _Busy extends Notifier<bool> {
  @override
  bool build() => false;

  Future<ExportFile> during(Future<ExportFile> Function() make) async {
    state = true;
    try {
      return await make();
    } finally {
      state = false;
    }
  }
}

/// Makes a file and opens «Поделиться» with it.
class ExportButton extends ConsumerStatefulWidget {
  const ExportButton({
    super.key,
    required this.label,
    required this.make,
    this.onDone,
    this.isMain = false,
  });

  final String label;

  /// Null while the records are not read yet: the button is off.
  final Future<ExportFile> Function()? make;

  /// Called with [ShareOutcome.shared] or [ShareOutcome.downloaded] and the time
  /// when the file was made.
  final void Function(ShareOutcome outcome, DateTime madeAt)? onDone;
  final bool isMain;

  @override
  ConsumerState<ExportButton> createState() => _ExportButtonState();
}

class _ExportButtonState extends ConsumerState<ExportButton> {
  /// A file that waits for its second tap longer than this is made again: the
  /// settings may stay open for days while the herd changes.
  static const _fresh = Duration(minutes: 1);

  bool _making = false;

  /// Waits for another tap, see [ShareOutcome.needsTap].
  ({ExportFile file, DateTime madeAt})? _ready;

  Future<void> _press() async {
    final now = ref.read(clockProvider)();
    try {
      var ready = _ready;
      if (ready == null || now.difference(ready.madeAt) > _fresh) {
        setState(() {
          _making = true;
          _ready = null;
        });
        ready = (
          file: await ref.read(_busyProvider.notifier).during(widget.make!),
          madeAt: now,
        );
        if (!mounted) return;
      }
      final (:file, :madeAt) = ready;
      // Nothing may be awaited between a tap and sharing a ready file: the
      // browser opens «Поделиться» only right after a tap.
      final sharing = ref
          .read(phoneFilesProvider)
          .share(name: file.name, mimeType: file.mimeType, bytes: file.bytes);
      setState(() => _making = false);
      final outcome = await sharing;
      if (!mounted) return;
      setState(() => _ready = outcome == ShareOutcome.needsTap ? ready : null);
      if (outcome case ShareOutcome.shared || ShareOutcome.downloaded) {
        widget.onDone?.call(outcome, madeAt);
      }
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (!mounted) return;
      setState(() {
        _making = false;
        _ready = null;
      });
      showToast(context, AppLocalizations.of(context).errorUnknown);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final onPressed = ref.watch(_busyProvider) || widget.make == null
        ? null
        : _press;
    if (_ready != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Semantics(liveRegion: true, child: Text(l10n.exportReady)),
          FilledButton(onPressed: onPressed, child: Text(l10n.exportSend)),
        ],
      );
    }
    final label = Text(
      _making ? l10n.exportWait : widget.label,
      textAlign: TextAlign.center,
    );
    return widget.isMain
        ? FilledButton(onPressed: onPressed, child: label)
        : OutlinedButton(onPressed: onPressed, child: label);
  }
}
