import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Something on its way from one section of the app to another. A section stays
/// alive while it is not open, so it has to take this when it opens.
class Handover<T extends Object> extends Notifier<T?> {
  @override
  T? build() => null;

  void send(T thing) => state = thing;

  /// Gives it only once.
  T? take() {
    final thing = state;
    state = null;
    return thing;
  }
}
