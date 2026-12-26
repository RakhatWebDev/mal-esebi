import 'dart:async';

import 'package:app/ui/scan/tag_camera.dart';
import 'package:flutter/widgets.dart';

/// A camera that sees what the test shows it.
class FakeCamera extends TagCamera {
  FakeCamera({this.result = CameraState.on, this.hasLight = true});

  /// What happens when it is turned on.
  CameraState result;
  final bool hasLight;
  bool isRunning = false;
  bool isDisposed = false;

  @override
  Widget buildView() => const SizedBox.expand();

  @override
  Future<void> start() async {
    state.value = CameraState.starting;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (isDisposed) return;
    isRunning = result == CameraState.on;
    state.value = result;
    light.value = isRunning && hasLight ? false : null;
  }

  @override
  Future<void> stop() async {
    isRunning = false;
    state.value = CameraState.starting;
    light.value = null;
  }

  @override
  Future<void> setLight(bool on) async => light.value = on;

  /// One frame with these codes in it.
  void see(List<String> codes, {bool isWhole = true}) =>
      onCodes!([for (final text in codes) (text: text, isWhole: isWhole)]);

  /// Holds the camera over a code for a while.
  void scan(String code) {
    see([code]);
    see([code]);
  }

  @override
  void dispose() {
    isRunning = false;
    isDisposed = true;
    super.dispose();
  }
}
