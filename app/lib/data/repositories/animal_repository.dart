import '../../domain/models/models.dart';

/// Animals of the farm on this phone.
///
/// Every change is saved together with its [Op] in one transaction, so it works
/// offline and nothing is lost when the app is closed.
abstract interface class AnimalRepository {
  /// The whole herd in no particular order, again after every change. Has no
  /// animals that left it.
  ///
  /// Groups, counts, filters and the tasks of the «Сегодня» screen are pure
  /// functions of this list in `domain/`, not separate queries: a group depends
  /// on today's date and must be computed in one place only.
  Stream<List<HerdEntry>> watchHerd();

  /// Animals that left the herd, the last to leave first.
  Stream<List<HerdEntry>> watchLeft();

  /// Null when there is no such animal or it was deleted. One that left the
  /// herd is still here.
  Stream<Animal?> watchAnimal(String id);

  /// The animal in the herd with this tag. Spaces around [tag] are ignored.
  Future<Animal?> findByTag(String tag);

  /// The drawing for the list, null when there is none.
  Future<String?> avatar(String id);

  /// Returns the id of the new animal, together with [firstWeighing] when given.
  ///
  /// When it is the calf that its mother was expected to have, clears her
  /// [Animal.dueDate].
  ///
  /// Throws [EmptyTagException] or [TagTakenException].
  Future<String> add(AnimalDraft draft, {WeighingDraft? firstWeighing});

  /// Adds up to [maxBatch] animals in one transaction and skips taken tags.
  /// Clears [Animal.dueDate] of the mothers like [add], but only the one that
  /// is known here: the next one, set meanwhile on another phone, stays.
  Future<BatchResult> addBatch(List<AnimalDraft> drafts);

  /// Adds what is missing on the cards of up to [maxBatch] animals, in one
  /// transaction. Has what was [found] about them in a list, by their ids; the
  /// tag, the species and the sex there do not matter.
  ///
  /// What the cards have by now is never changed, see `completed` in `domain/`.
  /// Neither is what people enter on other phones before they get this.
  /// Skips the examples and the animals that are not in the herd. Returns how
  /// many cards were changed.
  Future<int> completeBatch(Map<String, AnimalDraft> found);

  /// Saves the fields that differ between [from] and [to].
  ///
  /// [from] is the animal as the form was opened with. Only the difference is
  /// saved, so an edit made meanwhile on another phone is not undone.
  ///
  /// Another tag is taken for a corrected mistake, so the old one is not kept.
  /// A tag is replaced with [setTag].
  ///
  /// Throws [EmptyTagException] or [TagTakenException].
  Future<void> edit({required Animal from, required Animal to});

  /// Gives an official tag instead of a temporary number, or a new tag instead
  /// of a lost one. The old tag goes to [Animal.oldTags], a temporary number
  /// does not. [inzh] and [registeredDate] are changed only when given.
  ///
  /// Throws [EmptyTagException] or [TagTakenException].
  Future<void> setTag(
    String id,
    String tag, {
    String? inzh,
    CalendarDate? registeredDate,
  });

  /// Saves the month in which [day] is as the month of the expected calving.
  /// Null when none is expected.
  Future<void> setDueDate(String id, CalendarDate? day);

  /// Marks that an animal left the herd on [date]. Its history stays, and its
  /// tag can be given to another animal.
  ///
  /// [kg] is saved as a weighing on that day. [salePrice] in tenge is kept only
  /// for [LeftReason.sold]. For an animal that left before, corrects the day,
  /// the reason and the price.
  ///
  /// Throws [InvalidWeightException].
  Future<void> leave(
    String id, {
    required CalendarDate date,
    required LeftReason reason,
    int? salePrice,
    double? kg,
  });

  /// Brings an animal that left back to the herd, with a new [tag] if given.
  ///
  /// Throws [TagTakenException] when another animal has the tag now.
  Future<void> returnToHerd(String id, {String? tag});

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
    this.tagTemp = false,
    this.oldTags = const [],
    required this.species,
    required this.sex,
    this.birthDate,
    this.birthApprox = false,
    this.motherTag,
    this.sireTag,
    this.sireNo,
    this.inzh,
    this.registeredDate,
    this.dueDate,
    this.purchaseDate,
    this.leftDate,
    this.leftReason,
    this.salePrice,
    this.hasAvatar = false,
    this.isExample = false,
    this.tagConflict = false,
    this.lastWeighing,
  });

  final String id;
  final String tag;
  final bool tagTemp;
  final List<String> oldTags;
  final Species species;
  final Sex sex;
  final CalendarDate? birthDate;
  final bool birthApprox;
  final String? motherTag;
  final String? sireTag;
  final String? sireNo;
  final String? inzh;
  final CalendarDate? registeredDate;
  final CalendarDate? dueDate;
  final CalendarDate? purchaseDate;
  final CalendarDate? leftDate;
  final LeftReason? leftReason;
  final int? salePrice;
  final bool hasAvatar;
  final bool isExample;
  final bool tagConflict;

  /// The latest by date, then by the time it was entered.
  final Weighing? lastWeighing;
}

/// A new animal from the «Добавить» screen or from a list. The fields are as in
/// [Animal].
class AnimalDraft {
  const AnimalDraft({
    required this.tag,
    this.tagTemp = false,
    required this.species,
    required this.sex,
    this.breed,
    this.birthDate,
    this.birthApprox = false,
    this.motherTag,
    this.sireTag,
    this.sireNo,
    this.inzh,
    this.registeredDate,
    this.ibsprNo,
    this.dueDate,
    this.purchaseDate,
    this.notes,
    this.isExample = false,
  });

  final String tag;
  final bool tagTemp;
  final Species species;
  final Sex sex;
  final String? breed;
  final CalendarDate? birthDate;
  final bool birthApprox;
  final String? motherTag;
  final String? sireTag;
  final String? sireNo;
  final String? inzh;
  final CalendarDate? registeredDate;
  final String? ibsprNo;
  final CalendarDate? dueDate;
  final CalendarDate? purchaseDate;
  final String? notes;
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
