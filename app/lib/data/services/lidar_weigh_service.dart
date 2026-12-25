import '../../domain/models/models.dart';

/// Weighing by photo on an iPhone Pro.
abstract interface class LidarWeighService {
  /// False on Android, in the browser and on an iPhone without lidar. The
  /// «По фото» button is shown only when true.
  Future<bool> isSupported();

  /// Opens the camera and returns when the person saves, or gives up.
  Future<LidarResult> weigh(LidarRequest request);
}

/// What is known about the animal before the photo. The model uses it, so the
/// age must not be guessed: null when unknown.
class LidarRequest {
  const LidarRequest({required this.sex, this.ageMonths, this.bodyCondition});

  final Sex sex;
  final int? ageMonths;

  /// From 1 (thin) to 5 (fat), optional.
  final int? bodyCondition;
}

/// A refusal has a reason and no weight, so a number can never be shown for a
/// bad photo.
sealed class LidarResult {
  const LidarResult();
}

class LidarWeight extends LidarResult {
  const LidarWeight({
    required this.kg,
    required this.kgLow,
    required this.kgHigh,
    required this.measurements,
    required this.modelVersion,
    required this.photoPath,
    required this.photoWidth,
    required this.photoHeight,
  });

  final double kg;

  /// The 80 % range.
  final double kgLow;
  final double kgHigh;
  final Measurements measurements;
  final String modelVersion;

  /// The best frame, a file on this phone.
  final String photoPath;
  final int photoWidth;
  final int photoHeight;
}

class LidarRefusal extends LidarResult {
  const LidarRefusal(this.reason);

  final RefusalReason reason;
}

class LidarCancelled extends LidarResult {
  const LidarCancelled();
}

/// Why no frame passed the checks of `docs/03-PHOTO-WEIGHT.md` §2.
enum RefusalReason {
  noAnimal,

  /// Part of the animal is outside the frame.
  cropped,

  /// Another animal or a fence is in the way.
  covered,
  legsHidden,

  /// Not from the side.
  wrongAngle,
  tooClose,
  tooFar,

  /// Too few pixels with depth, e.g. in bright sun.
  poorDepth,
}
