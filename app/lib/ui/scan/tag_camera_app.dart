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
      _pass,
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
  Object? _lastFrame;

  /// Android and iPhone have different names for the same code.
  static const _itf = {BarcodeFormat.itf2of5, BarcodeFormat.itf14};

  void _pass(BarcodeCapture frame) {
    // After a start that has failed, the package gives every frame twice.
    if (identical(frame.raw, _lastFrame)) return;
    _lastFrame = frame.raw;
    onCodes?.call([
      for (final code in frame.barcodes)
        if (code.rawValue case final text?)
          (text: text, isWhole: !_itf.contains(code.format)),
    ]);
  }

  /// The scanner that was open before has not let the camera go yet.
  bool get _isTaken =>
      _controller.value.error?.errorCode ==
      MobileScannerErrorCode.controllerAlreadyInitialized;

  void _follow() {
    final now = _controller.value;
    state.value = switch (now.error?.errorCode) {
      MobileScannerErrorCode.permissionDenied => CameraState.noAccess,
      _ when _isTaken => CameraState.starting,
      null => now.isRunning ? CameraState.on : CameraState.starting,
      _ => CameraState.broken,
    };
    light.value = now.isRunning && now.torchState != TorchState.unavailable
        ? now.torchState == TorchState.on
        : null;
  }

  @override
  Widget buildView() => LayoutBuilder(
    builder: (_, place) => MobileScanner(
      controller: _controller,
      // Only what the person sees, not all that the camera sees.
      scanWindow: Offset.zero & place.biggest,
      // The screen tells when to start and to stop.
      useAppLifecycleState: false,
      placeholderBuilder: (_) => const SizedBox.expand(),
      errorBuilder: (_, _) => const SizedBox.expand(),
    ),
  );

  @override
  Future<void> start() async {
    _isWanted = true;
    if (_controller.value.isStarting) return;
    try {
      await _controller.start();
      while (_isWanted && _isTaken) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        if (_isWanted) await _controller.start();
      }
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
    _isWanted = false;
    _controller.removeListener(_follow);
    unawaited(_codes.cancel());
    unawaited(_controller.dispose());
    super.dispose();
  }
}
