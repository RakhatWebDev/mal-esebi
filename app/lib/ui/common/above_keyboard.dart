import 'package:flutter/widgets.dart';

/// Scrolls [child], which is pressed next, above the keyboard while one of
/// [fields] has the cursor.
///
/// The number keyboard of an iPhone has no key that goes on. The ✓ over it only
/// closes it, and a person who takes it for «save» loses the number.
class AboveKeyboard extends StatefulWidget {
  const AboveKeyboard({super.key, required this.fields, required this.child});

  final List<FocusNode> fields;
  final Widget child;

  @override
  State<AboveKeyboard> createState() => _AboveKeyboardState();
}

class _AboveKeyboardState extends State<AboveKeyboard>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_show);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_show);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Called while the keyboard opens.
  @override
  void didChangeMetrics() => _show();

  /// What was typed can bring a text that moves the child down.
  @override
  void didUpdateWidget(AboveKeyboard old) {
    super.didUpdateWidget(old);
    _show();
  }

  void _show() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final field = widget.fields.where((field) => field.hasFocus).firstOrNull;
      if (field == null) return;
      // With some room, so that a thumb does not hit the keyboard instead.
      _scrollTo(context, room: 12);
      // On a small screen there may be no room for both.
      _scrollTo(field.context!, room: 20);
    });
  }

  void _scrollTo(BuildContext context, {required double room}) {
    final box = context.findRenderObject()!;
    box.showOnScreen(rect: box.paintBounds.inflate(room));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
