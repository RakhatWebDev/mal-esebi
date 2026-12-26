import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'tag_camera.dart';

/// The camera in the installed app.
class PhoneCamera extends TagCamera {
  PhoneCamera() {
    _controller.addListener(_follow);
    _codes = _controller.barcodes.listen(
      (found) => onCodes?.call([
        for (final code in found.barcodes)
          if (code.rawValue case final text?)
            (text: text, isWhole: !_itf.contains(code.format)),
      ]),
      // One bad frame, the next one can be good.
      onError: (Object _) {},
    );
  }

  final _controller = MobileScannerController(
    autoStart: false,
    formats: const [
      BarcodeFormat.code128,
      BarcodeFormat.code39,
      BarcodeFormat.itf2of5,
      BarcodeFormat.ean13,
      BarcodeFormat.qrCode,
      BarcodeFormat.dataMatrix,
    ],
    detectionTimeoutMs: 100,
    // The frame is filled from further away, where the camera can focus.
    initialZoom: defaultTargetPlatform == TargetPlatform.android ? 2 : null,
  );
  late final StreamSubscription<BarcodeCapture> _codes;
  bool _isWanted = false;

  /// Android and iPhone have different names for the same code.
  static const _itf = {BarcodeFormat.itf2of5, BarcodeFormat.itf14};

  void _follow() {
    final now = _controller.value;
    state.value = switch (now.error?.errorCode) {
      MobileScannerErrorCode.permissionDenied => CameraState.noAccess,
      null => now.isRunning ? CameraState.on : CameraState.starting,
      _ => CameraState.broken,
    };
    light.value = now.isRunning && now.torchState != TorchState.unavailable
        ? now.torchState == TorchState.on
        : null;
  }

  @override
  Widget buildView() => MobileScanner(
    controller: _controller,
    // The screen tells when to start and to stop.
    useAppLifecycleState: false,
    placeholderBuilder: (_) => const SizedBox.expand(),
    errorBuilder: (_, _) => const SizedBox.expand(),
  );

  @override
  Future<void> start() async {
    _isWanted = true;
    if (_controller.value.isStarting) return;
    try {
      await _controller.start();
    } on MobileScannerException {
      // Closed before the camera has started. Other errors are in its value.
    }
    // It cannot be stopped while it is starting.
    if (!_isWanted) await _controller.stop();
  }

  @override
  Future<void> stop() {
    _isWanted = false;
    return _controller.stop();
  }

  @override
  Future<void> setLight(bool on) async {
    if (light.value == !on) await _controller.toggleTorch();
  }

  @override
  void dispose() {
    _controller.removeListener(_follow);
    unawaited(_codes.cancel());
    unawaited(_controller.dispose());
    super.dispose();
  }
}
