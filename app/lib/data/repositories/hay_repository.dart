import '../../domain/models/models.dart';

/// Hay stock and norms. Each setter saves right away.
abstract interface class HayRepository {
  Stream<HayConfig> watch();

  /// From 0 to 366. After the winter it is for the next one, so the hay that
  /// was already eaten is taken off the stock first.
  Future<void> setDaysOnHay(int days);

  /// First day on hay. While it is null the stock does not decrease. When it
  /// is in the next winter, the hay that was already eaten is taken off first.
  Future<void> setFeedingFrom(CalendarDate? day);

  /// Tonnes that there are today, 0 or more.
  Future<void> setStock(double tonnes);

  /// Weight of one bale, from 1 to 2000 kg. Null while the stock is entered in
  /// tonnes.
  Future<void> setBaleKg(int? kg);

  /// Kilograms per head per day, 0 or more. Acts from today: the hay that was
  /// already eaten is taken off the stock first.
  Future<void> setNorm(AnimalGroup group, double kg);

  /// Added to the norms in frost, from 0 to 100. Acts from today like a norm.
  Future<void> setFrostPercent(int percent);
}
