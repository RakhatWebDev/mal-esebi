import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart';

import 'scanned_code.dart';
import 'tag_camera.dart';

/// The camera in a browser. `web/scan/worker.js` reads the codes: Safari cannot
/// do it itself, and Chrome may first have to download what it needs.
class PhoneCamera extends TagCamera {
  final _video = HTMLVideoElement()
    // Safari would open the video over the whole screen.
    ..playsInline = true
    ..muted = true
    ..autoplay = true
    ..style.width = '100%'
    ..style.height = '100%'
    ..style.objectFit = 'cover';
  final _canvas = HTMLCanvasElement();
  late final _frame =
      _canvas.getContext('2d', {'willReadFrequently': true}.jsify())!
          as CanvasRenderingContext2D;

  Worker? _reader;
  MediaStreamTrack? _track;

  /// The part of the picture that the person sees, set by the view.
  double _aspectRatio = 1;

  /// Grows with every start and stop. A start that finds another number after
  /// waiting for the phone is out of date.
  int _turn = 0;

  @override
  Widget buildView() => LayoutBuilder(
    builder: (_, place) {
      _aspectRatio = place.maxWidth / place.maxHeight;
      return HtmlElementView.fromTagName(
        tagName: 'div',
        onElementCreated: (element) => (element as HTMLElement)
          // The page is scrolled by the picture too.
          ..style.pointerEvents = 'none'
          ..append(_video),
      );
    },
  );

  @override
  Future<void> start() async {
    final turn = ++_turn;
    _release();
    state.value = CameraState.starting;
    try {
      final stream = await window.navigator.mediaDevices
          .getUserMedia(
            MediaStreamConstraints(
              video: {
                'facingMode': 'environment',
                'width': {'ideal': 1920},
                'height': {'ideal': 1080},
              }.jsify()!,
            ),
          )
          .toDart;
      final track = stream.getVideoTracks().toDart.first;
      if (turn != _turn) return track.stop();
      _track = track;
      // The phone took the camera away, for a call for example.
      track.onended = ((Event _) {
        if (turn == _turn) _fail(CameraState.broken);
      }).toJS;
      _video.srcObject = stream;
      state.value = CameraState.on;
      light.value = _hasLight(track) ? false : null;
      unawaited(_read(turn));
      await _tune(light: false);
    } on Object catch (error) {
      if (turn != _turn) return;
      _fail(_isDenied(error) ? CameraState.noAccess : CameraState.broken);
    }
  }

  @override
  Future<void> stop() async {
    _turn++;
    _release();
    state.value = CameraState.starting;
  }

  void _fail(CameraState reason) {
    _turn++;
    _release();
    state.value = reason;
  }

  void _release() {
    _track?.stop();
    _track = null;
    _video.srcObject = null;
    _reader?.terminate();
    _reader = null;
    light.value = null;
  }

  @override
  Future<void> setLight(bool on) async {
    if (light.value == null) return;
    await _tune(light: on);
    // What the track itself says about the light is wrong in Safari:
    // https://bugs.webkit.org/show_bug.cgi?id=280970
    if (light.value != null) light.value = on;
  }

  /// Sets everything at once: the browser forgets what was asked before.
  Future<void> _tune({required bool light}) async {
    final track = _track;
    if (track == null || !track.has('getCapabilities')) return;
    final can = track.getCapabilities() as JSObject;
    final wanted = {
      // An iPhone Pro does not focus closer than about 20 cm. With the zoom the
      // tag fills the frame from further away.
      'zoom': ?_zoom(can),
      if (_modes(can['focusMode']).contains('continuous'))
        'focusMode': 'continuous',
      if (_hasLight(track)) 'torch': light,
    };
    if (wanted.isEmpty) return;
    try {
      await track
          .applyConstraints(
            {
                  'advanced': [wanted],
                }.jsify()!
                as MediaTrackConstraints,
          )
          .toDart;
    } on Object {
      // The camera works without this as well.
    }
  }

  static double? _zoom(JSObject can) {
    final range = can['zoom'].dartify();
    if (range case {'min': final num min, 'max': final num max}) {
      // On an iPhone 1 is the main camera and 0.5 the wide one.
      final zoom = 2.0 * (min < 1 ? 1 : min);
      return zoom > max ? null : zoom;
    }
    return null;
  }

  static bool _hasLight(MediaStreamTrack track) =>
      track.has('getCapabilities') &&
      // Newer browsers give a list of what can be asked for.
      switch ((track.getCapabilities() as JSObject)['torch'].dartify()) {
        final bool can => can,
        final List<Object?> can => can.contains(true),
        _ => false,
      };

  static List<Object?> _modes(JSAny? modes) => switch (modes.dartify()) {
    final List<Object?> list => list,
    _ => const [],
  };

  /// Not a type check: without HTTPS there is no camera at all, and the error
  /// is one of Dart.
  static bool _isDenied(Object error) => '$error'.startsWith('NotAllowedError');

  /// Sends one frame after another to the reader.
  ///
  /// The reader finds lines of a bar code only when they cross all of it, which
  /// they do not on a tag that hangs askew. So the frames are turned by
  /// different angles, until the number of a tag is read.
  Future<void> _read(int turn) async {
    final reader = _reader = Worker('scan/worker.js'.toJS);
    Completer<List<BarCode>>? answer;
    reader
      ..onmessage = ((MessageEvent event) {
        answer?.complete([
          for (final code in (event.data as JSArray<_Code>).toDart)
            (text: code.text, isWhole: !code.format.startsWith('ITF')),
        ]);
      }).toJS
      ..onerror = ((Event _) {
        if (turn == _turn) _fail(CameraState.broken);
      }).toJS;

    const angles = [0, 20, -20, 40, -40];
    for (var i = 0; turn == _turn;) {
      await _nextPicture();
      if (turn != _turn) return;
      final frame = _takeFrame(angles[i % angles.length]);
      if (frame != null) {
        answer = Completer();
        final pixels = frame.data.toDart.buffer.toJS;
        reader.postMessage(
          {
            'pixels': pixels,
            'width': frame.width,
            'height': frame.height,
          }.jsify(),
          [pixels].toJS,
        );
        final codes = await answer.future;
        if (turn != _turn) return;
        // A tag that hangs askew can give pieces of its number as well.
        if (!codes.any((code) => readInzhFrom(code.text) != null)) i++;
        if (codes.isNotEmpty) onCodes?.call(codes);
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  }

  /// In the dark a camera gives only a few pictures in a second. The same one
  /// read again proves nothing, see [CodeChecker].
  Future<void> _nextPicture() async {
    if (!_video.has('requestVideoFrameCallback')) return;
    final next = Completer<void>();
    _video.requestVideoFrameCallback(
      ((JSAny? _, JSAny? _) => next.complete()).toJS,
    );
    // Better read slowly than never, if the browser does not tell.
    await next.future.timeout(const Duration(seconds: 1), onTimeout: () {});
  }

  /// What is seen on the screen now, turned by [angle] degrees around the
  /// middle.
  ImageData? _takeFrame(int angle) {
    final (width, height) = (_video.videoWidth, _video.videoHeight);
    if (width == 0 || height == 0) return null;
    final seenWidth = min(width.toDouble(), height * _aspectRatio);
    final scale = min(1.0, _maxWidth / seenWidth);
    final (w, h) = (
      (seenWidth * scale).round(),
      (seenWidth / _aspectRatio * scale).round(),
    );
    // This also clears it, so only when needed.
    if (_canvas.width != w) _canvas.width = w;
    if (_canvas.height != h) _canvas.height = h;
    _frame
      ..clearRect(0, 0, w, h)
      ..save()
      ..translate(w / 2, h / 2)
      ..rotate(angle * pi / 180)
      // Without the tags around the picture: the person does not see them.
      ..beginPath()
      ..rect(-w / 2, -h / 2, w, h)
      ..clip()
      ..drawImage(
        _video,
        -width * scale / 2,
        -height * scale / 2,
        width * scale,
        height * scale,
      )
      ..restore();
    return _frame.getImageData(0, 0, w, h);
  }

  static const _maxWidth = 1280;

  @override
  void dispose() {
    _turn++;
    _release();
    super.dispose();
  }
}

extension type _Code(JSObject _) implements JSObject {
  external String get text;
  external String get format;
}
