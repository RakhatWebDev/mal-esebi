import '../../domain/models/models.dart';

/// Animals of the farm on this phone.
///
/// Every change is saved together with its [Op] in one transaction, so it works
/// offline and nothing is lost when the app is closed.
abstract interface class AnimalRepository {
  /// The whole live herd in no particular order, again after every change.
  ///
  /// Groups, counts, filters and the tasks of the «Сегодня» screen are pure
  /// functions of this list in `domain/`, not separate queries: a group depends
  /// on today's date and must be computed in one place only.
  Stream<List<HerdEntry>> watchHerd();

  /// Null when there is no such animal or it was deleted.
  Stream<Animal?> watchAnimal(String id);

  /// The live animal with this tag. Spaces around [tag] are ignored.
  Future<Animal?> findByTag(String tag);

  /// The drawing for the list, null when there is none.
  Future<String?> avatar(String id);

  /// Returns the id of the new animal, together with [firstWeighing] when given.
  ///
  /// Throws [EmptyTagException] or [TagTakenException].
  Future<String> add(AnimalDraft draft, {WeighingDraft? firstWeighing});

  /// Adds up to [maxBatch] animals in one transaction and skips taken tags.
  Future<BatchResult> addBatch(List<AnimalDraft> drafts);

  /// Saves the fields that differ between [from] and [to].
  ///
  /// [from] is the animal as the form was opened with. Only the difference is
  /// saved, so an edit made meanwhile on another phone is not undone.
  ///
  /// Throws [EmptyTagException] or [TagTakenException].
  Future<void> edit({required Animal from, required Animal to});

  Future<void> delete(String id);

  /// Deletes the examples and returns how many there were.
  Future<int> deleteExamples();

  static const maxBatch = 300;
}

/// What lists, filters and counts need to know about an animal.
///
/// Has no avatar: 1000 drawings of 20 KB are too much to load at once.
class HerdEntry {
  const HerdEntry({
    required this.id,
    required this.tag,
    required this.species,
    required this.sex,
    this.birthDate,
    this.birthApprox = false,
    this.hasAvatar = false,
    this.isExample = false,
    this.tagConflict = false,
    this.lastWeighing,
  });

  final String id;
  final String tag;
  final Species species;
  final Sex sex;
  final CalendarDate? birthDate;
  final bool birthApprox;
  final bool hasAvatar;
  final bool isExample;
  final bool tagConflict;

  /// The latest by date, then by the time it was entered.
  final Weighing? lastWeighing;
}

/// A new animal from the «Добавить» screen.
class AnimalDraft {
  const AnimalDraft({
    required this.tag,
    required this.species,
    required this.sex,
    this.breed,
    this.birthDate,
    this.birthApprox = false,
    this.motherTag,
    this.isExample = false,
  });

  final String tag;
  final Species species;
  final Sex sex;
  final String? breed;
  final CalendarDate? birthDate;
  final bool birthApprox;
  final String? motherTag;
  final bool isExample;
}

class BatchResult {
  const BatchResult({required this.added, required this.skipped});

  final int added;

  /// Animals whose tag was already in the herd.
  final int skipped;
}

/// A weighing that is not saved yet.
class WeighingDraft {
  const WeighingDraft({
    required this.date,
    required this.kg,
    this.source = WeighingSource.scale,
    this.kgLow,
    this.kgHigh,
    this.photoId,
    this.measurements,
    this.modelVersion,
  }) : assert(
         source != WeighingSource.photo || (kgLow != null && kgHigh != null),
         'A weight from a photo needs its range',
       );

  final CalendarDate date;
  final double kg;
  final WeighingSource source;
  final double? kgLow;
  final double? kgHigh;
  final String? photoId;
  final Measurements? measurements;
  final String? modelVersion;
}

class EmptyTagException implements Exception {
  const EmptyTagException();
}

class TagTakenException implements Exception {
  const TagTakenException(this.tag);

  final String tag;

  @override
  String toString() => 'Tag $tag is already in the herd';
}
