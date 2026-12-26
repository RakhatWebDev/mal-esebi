import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the browser may forget the bar with ✓ over the keyboard, as Safari
/// on iOS 27.2 does.
final forgetsKeyboardBarProvider = Provider<bool>(
  (ref) => kIsWeb && defaultTargetPlatform == TargetPlatform.iOS,
);

/// Keeps the screens above the bar with ✓ that an iPhone has over its keyboard.
///
/// Safari on iOS 27.2 tells the right height of the page when the keyboard
/// opens, and sometimes a larger one a moment later, as if the bar were not
/// there. The bar then hides what the page has under it, such as the button
/// that saves.
///
/// It can go when Safari no longer does that. To see it, print
/// `visualViewport.height` on every `resize` of `visualViewport` and touch the
/// weight in «Выбытие» several times, in an app from the Home Screen. On an
/// iPhone 18 Pro it was 812, then 442 and 0.3 to 0.9 seconds later 510.
class AboveKeyboardBar extends ConsumerStatefulWidget {
  const AboveKeyboardBar({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AboveKeyboardBar> createState() => _AboveKeyboardBarState();
}

class _AboveKeyboardBarState extends ConsumerState<AboveKeyboardBar> {
  var _size = Size.zero;
  var _covered = 0.0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final MediaQueryData(:size, viewInsets: EdgeInsets(:bottom)) =
        MediaQuery.of(context);
    final isSameKeyboard = bottom > 0 && size == _size;
    _covered = isSameKeyboard ? max(_covered, bottom) : bottom;
    _size = size;
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(forgetsKeyboardBarProvider)) return widget.child;
    final screen = MediaQuery.of(context);
    return MediaQuery(
      data: screen.copyWith(
        viewInsets: screen.viewInsets.copyWith(bottom: _covered),
      ),
      child: widget.child,
    );
  }
}
