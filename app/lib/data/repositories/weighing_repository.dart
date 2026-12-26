import '../../domain/models/models.dart';
import 'animal_repository.dart';

/// Weighings. They are never edited: delete a wrong one and add it again.
abstract interface class WeighingRepository {
  /// History of one animal, newest first.
  Stream<List<Weighing>> watchHistory(String animalId);

  /// Weighings of the herd on one day, the last entered first. Has no animals
  /// that left it.
  Stream<List<Weighing>> watchDay(CalendarDate day);

  /// Returns the id of the new weighing.
  ///
  /// Throws [InvalidWeightException] unless the weight is more than 0 and less
  /// than [Weighing.maxKg].
  Future<String> add(String animalId, WeighingDraft draft);

  Future<void> delete(String id);
}

class InvalidWeightException implements Exception {
  const InvalidWeightException(this.kg);

  final double kg;

  @override
  String toString() => 'Not a possible weight: $kg kg';
}
