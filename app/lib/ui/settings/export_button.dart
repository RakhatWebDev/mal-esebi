import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/export/phone_files.dart';
import '../../l10n/app_localizations.dart';
import '../common/toast.dart';

typedef ExportFile = ({String name, String mimeType, Uint8List bytes});

/// Makes a file and opens «Поделиться» with it.
class ExportButton extends ConsumerStatefulWidget {
  const ExportButton({
    super.key,
    required this.label,
    required this.make,
    this.onShared,
    this.isMain = false,
  });

  final String label;

  /// Null while the records are not read yet: the button is off.
  final Future<ExportFile> Function()? make;
  final VoidCallback? onShared;
  final bool isMain;

  @override
  ConsumerState<ExportButton> createState() => _ExportButtonState();
}

class _ExportButtonState extends ConsumerState<ExportButton> {
  bool _making = false;

  /// Waits for another tap, see [ShareOutcome.needsTap].
  ExportFile? _ready;

  Future<void> _press() async {
    try {
      var file = _ready;
      if (file == null) {
        setState(() => _making = true);
        file = await widget.make!();
        if (!mounted) return;
      }
      // Nothing may be awaited between a tap and sharing a ready file: the
      // browser opens «Поделиться» only right after a tap.
      final sharing = ref
          .read(phoneFilesProvider)
          .share(name: file.name, mimeType: file.mimeType, bytes: file.bytes);
      setState(() => _making = false);
      final outcome = await sharing;
      if (!mounted) return;
      setState(() => _ready = outcome == ShareOutcome.needsTap ? file : null);
      if (outcome == ShareOutcome.shared) widget.onShared?.call();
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
    if (_ready != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Semantics(liveRegion: true, child: Text(l10n.exportReady)),
          FilledButton(onPressed: _press, child: Text(l10n.exportSend)),
        ],
      );
    }
    final onPressed = _making || widget.make == null ? null : _press;
    final label = Text(
      _making ? l10n.exportWait : widget.label,
      textAlign: TextAlign.center,
    );
    return widget.isMain
        ? FilledButton(onPressed: onPressed, child: label)
        : OutlinedButton(onPressed: onPressed, child: label);
  }
}
