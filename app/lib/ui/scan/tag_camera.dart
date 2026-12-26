import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'tag_camera_app.dart' if (dart.library.js_interop) 'tag_camera_web.dart';

/// Makes a new camera each time.
final tagCameraProvider = Provider<TagCamera Function()>(
  (ref) => PhoneCamera.new,
);

/// Looks for bar codes with the camera of the phone. Needs no network.
abstract class TagCamera {
  final state = ValueNotifier(CameraState.starting);

  /// Whether the light is on. Null when there is none, or the camera is off.
  final light = ValueNotifier<bool?>(null);

  /// Gets the codes of every frame that has any.
  ValueChanged<List<BarCode>>? onCodes;

  /// The picture of the camera. Fills its place and is cut at the edges.
  Widget buildView();

  /// Turns the camera on. The phone may ask the person for permission.
  Future<void> start();

  /// Turns the camera off, also when it is only starting.
  Future<void> stop();

  Future<void> setLight(bool on);

  @mustCallSuper
  void dispose() {
    onCodes = null;
    state.dispose();
    light.dispose();
  }
}

enum CameraState {
  starting,
  on,

  /// The person or the phone does not allow to use the camera.
  noAccess,

  /// There is no camera, or it does not start.
  broken,
}

/// What a bar code says. [isWhole] is false when it can be a part of a longer
/// code: only some kinds of codes show where they end.
typedef BarCode = ({String text, bool isWhole});
