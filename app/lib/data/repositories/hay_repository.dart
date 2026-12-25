import '../../domain/models/models.dart';

/// Hay stock and norms. Each setter saves right away.
abstract interface class HayRepository {
  Stream<HayConfig> watch();

  /// From 0 to 366.
  Future<void> setDaysOnHay(int days);

  /// Tonnes, 0 or more.
  Future<void> setStock(double tonnes);

  /// Kilograms per head per day, 0 or more.
  Future<void> setNorm(AnimalGroup group, double kg);
}
