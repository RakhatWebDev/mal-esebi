import '../../domain/models/models.dart';

/// Hay stock and norms. Each setter saves right away. Only [setStock] changes
/// the stock, what was eaten since then is computed by `hayPlan`.
abstract interface class HayRepository {
  Stream<HayConfig> watch();

  /// From 0 to 366, for this winter and the next ones. Needs the whole number,
  /// not each digit of it: with the first digit of 40 the winter is over, and a
  /// winter that is over keeps its days.
  Future<void> setDaysOnHay(int days);

  /// First day on hay. While it is null the stock does not decrease. A day
  /// after the end of a winter begins the next one, any other day corrects it.
  ///
  /// [days] is the length of that winter. When both are changed, give them
  /// together: after [setDaysOnHay] alone the winter from before could be over,
  /// and then it would stay beside the new one.
  Future<void> setFeedingFrom(CalendarDate? day, {int? days});

  /// Tonnes that there are today, 0 or more.
  Future<void> setStock(double tonnes);

  /// Weight of one bale, from 1 to 2000 kg. Null while the stock is entered in
  /// tonnes.
  Future<void> setBaleKg(int? kg);

  /// Kilograms per head per day, 0 or more. Acts from today.
  Future<void> setNorm(AnimalGroup group, double kg);

  /// Added to the norms in frost, from 0 to 100. Acts from today until it is
  /// set to 0.
  Future<void> setFrostPercent(int percent);
}
