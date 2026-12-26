import 'package:app/ui/scan/tag_camera.dart';
import 'package:app/ui/scan/tag_camera_app.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart'
    show MobileScannerController, MobileScannerPlatform;
// The package keeps one for all scanners, and every test needs a new one.
// ignore: implementation_imports
import 'package:mobile_scanner/src/method_channel/mobile_scanner_method_channel.dart';

/// The camera of the installed app with a phone that is played by the test.
void main() {
  setUp(() {
    MobileScannerPlatform.instance = MethodChannelMobileScanner();
    MobileScannerController.resetPlatformSessionOwner();
  });

  Future<PhoneCamera> open(WidgetTester tester) async {
    final camera = PhoneCamera();
    await tester.pumpWidget(MaterialApp(home: camera.buildView()));
    await camera.start();
    await tester.pump();
    return camera;
  }

  Future<void> close(WidgetTester tester, PhoneCamera camera) async {
    await tester.pumpWidget(const SizedBox());
    camera.dispose();
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('a tag is told once for every frame', (tester) async {
    final phone = _Phone();
    final camera = await open(tester);
    final frames = <List<BarCode>>[];
    camera.onCodes = frames.add;
    expect(camera.state.value, CameraState.on);
    await phone.shows('39807112345678');
    expect(frames, [
      [(text: '39807112345678', isWhole: true)],
    ]);
    await phone.shows('39807112345678');
    expect(frames, hasLength(2));
    await close(tester, camera);
    expect(phone.isOn, isFalse);
  });

  testWidgets('also after the camera was not allowed at first', (tester) async {
    final phone = _Phone();
    phone.isAllowed = false;
    final camera = await open(tester);
    expect(camera.state.value, CameraState.noAccess);
    phone.isAllowed = true;
    await camera.stop();
    await camera.start();
    await tester.pump();
    expect(camera.state.value, CameraState.on);
    final frames = <List<BarCode>>[];
    camera.onCodes = frames.add;
    await phone.shows('39807112345678');
    expect(frames, hasLength(1));
    await close(tester, camera);
  });

  testWidgets('a part of an ITF code can look like a whole one', (
    tester,
  ) async {
    final phone = _Phone();
    final camera = await open(tester);
    final frames = <List<BarCode>>[];
    camera.onCodes = frames.add;
    await phone.shows('39807112345678', format: 128);
    expect(frames.single.single.isWhole, isFalse);
    await close(tester, camera);
  });

  testWidgets('waits until the scanner before it lets the camera go', (
    tester,
  ) async {
    final phone = _Phone();
    // One is still sliding away while the other one opens.
    final before = PhoneCamera();
    final camera = PhoneCamera();
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            Expanded(child: before.buildView()),
            Expanded(child: camera.buildView()),
          ],
        ),
      ),
    );
    await before.start();
    final started = camera.start();
    await tester.pump(const Duration(milliseconds: 50));
    expect(camera.state.value, CameraState.starting);
    before.dispose();
    await tester.pump(const Duration(milliseconds: 200));
    await started;
    expect(camera.state.value, CameraState.on);
    expect(phone.isOn, isTrue);
    await close(tester, camera);
    expect(phone.isOn, isFalse);
  });

  testWidgets('is off when the scanner is closed before the start', (
    tester,
  ) async {
    final phone = _Phone();
    final camera = PhoneCamera();
    await tester.pumpWidget(MaterialApp(home: camera.buildView()));
    final started = camera.start();
    await tester.pumpWidget(const SizedBox());
    camera.dispose();
    await tester.pump(const Duration(milliseconds: 200));
    await started;
    expect(phone.isOn, isFalse);
  });

  testWidgets('the light is there only when the phone has it', (tester) async {
    final phone = _Phone();
    var camera = await open(tester);
    expect(camera.light.value, isFalse);
    await camera.setLight(true);
    await tester.pump();
    expect(camera.light.value, isTrue);
    await close(tester, camera);

    phone.light = -1;
    camera = await open(tester);
    expect(camera.light.value, isNull);
    await close(tester, camera);
  });
}

/// Answers instead of the native part of the package.
class _Phone {
  /// Made inside of a test, to share its clock.
  _Phone() {
    _messenger
      ..setMockMethodCallHandler(_methods, _answer)
      ..setMockStreamHandler(
        _events,
        MockStreamHandler.inline(
          onListen: (_, events) {
            _sink = events;
          },
        ),
      )
      ..setMockStreamHandler(
        const EventChannel('$_name/deviceOrientation'),
        MockStreamHandler.inline(onListen: (_, _) {}),
      );
  }

  static const _name = 'dev.steenbakker.mobile_scanner/scanner';
  static const _methods = MethodChannel('$_name/method');
  static const _events = EventChannel('$_name/event');

  final _messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  MockStreamHandlerEventSink? _sink;
  bool isAllowed = true;
  bool isOn = false;

  /// -1 is a phone without it.
  int light = 0;

  Future<Object?> _answer(MethodCall call) async {
    switch (call.method) {
      case 'state':
        return isAllowed ? 1 : 0;
      case 'request':
        return isAllowed;
      case 'start':
        if (isOn) throw PlatformException(code: 'already started');
        isOn = true;
        return {
          'textureId': 1,
          'size': {'width': 1280.0, 'height': 720.0},
          'currentTorchState': light,
          'numberOfCameras': 1,
          'cameraDirection': 1,
          'sensorOrientation': 90,
          'handlesCropAndRotation': false,
          'naturalDeviceOrientation': 'PORTRAIT_UP',
          'initialDeviceOrientation': 'PORTRAIT_UP',
        };
      case 'stop':
        isOn = false;
      case 'toggleTorch':
        light = 1 - light;
        _sink?.success({'name': 'torchState', 'data': light});
    }
    return null;
  }

  Future<void> shows(String text, {int format = 1}) async {
    _sink!.success({
      'name': 'barcode',
      'data': [
        {'rawValue': text, 'format': format, 'type': 7},
      ],
      'image': {'width': 1280.0, 'height': 720.0},
    });
    await TestWidgetsFlutterBinding.instance.pump();
  }
}
