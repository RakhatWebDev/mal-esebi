import 'lidar_weigh_service.dart';

/// For phones and browsers without lidar.
class NoLidarWeighService implements LidarWeighService {
  const NoLidarWeighService();

  @override
  Future<bool> isSupported() async => false;

  @override
  Future<LidarResult> weigh(LidarRequest request) =>
      throw UnsupportedError('This device has no lidar');
}
