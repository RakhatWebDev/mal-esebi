// Drift checks refer to their own column.
// ignore_for_file: recursive_getters

import 'package:drift/drift.dart';

import '../../domain/models/models.dart';
import 'converters.dart';

// Column names and checks repeat backend/supabase/migrations/, so the server
// never refuses a row that the phone accepted.
//
// There are no foreign keys: rows from the server come in pages, and a weighing
// can arrive before its animal.

@UseRowClass(Farm)
class Farms extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get region => text()();
  TextColumn get joinCode => text().nullable()();
  TextColumn get settings =>
      text().map(const JsonTextConverter(FarmSettings.fromJson))();
  TextColumn get fieldTs => text().map(const FieldTsConverter())();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@UseRowClass(FarmMember)
class FarmMembers extends Table {
  TextColumn get farmId => text()();
  TextColumn get userId => text()();
  TextColumn get role => text().map(const CodeConverter(MemberRole.values))();
  TextColumn get displayName => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {farmId, userId};
}

// The tag is not unique here: two phones can give the same tag offline.
@UseRowClass(Animal)
@TableIndex(name: 'animals_tag', columns: {#tag})
class Animals extends Table {
  TextColumn get id => text()();
  TextColumn get farmId => text()();
  TextColumn get tag => text().check(
    tag.trim().equalsExp(tag) & tag.length.isBetweenValues(1, 40),
  )();
  BoolColumn get tagTemp => boolean()();
  TextColumn get oldTags => text().map(const TextListConverter())();
  TextColumn get species => text().map(const CodeConverter(Species.values))();
  TextColumn get sex => text().map(const CodeConverter(Sex.values))();
  TextColumn get breed => text().nullable()();
  TextColumn get birthDate =>
      text().map(const CalendarDateConverter()).nullable()();
  BoolColumn get birthApprox => boolean()();
  TextColumn get motherTag => text().nullable()();
  TextColumn get sireTag => text().nullable()();
  TextColumn get sireNo => text().nullable()();
  TextColumn get inzh => text().nullable()();
  TextColumn get registeredDate =>
      text().map(const CalendarDateConverter()).nullable()();
  TextColumn get ibsprNo => text().nullable()();
  TextColumn get dueDate =>
      text().map(const CalendarDateConverter()).nullable()();
  TextColumn get purchaseDate =>
      text().map(const CalendarDateConverter()).nullable()();
  TextColumn get leftDate =>
      text().map(const CalendarDateConverter()).nullable()();
  TextColumn get leftReason =>
      text().map(const CodeConverter(LeftReason.values)).nullable()();
  IntColumn get salePrice =>
      integer().nullable().check(salePrice.isBiggerOrEqualValue(0))();
  TextColumn get breedingStatus => text().nullable()();
  TextColumn get photoId => text().nullable()();
  TextColumn get avatar => text().nullable()();
  TextColumn get notes => text().nullable()();
  BoolColumn get isExample => boolean()();
  BoolColumn get tagConflict => boolean()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  TextColumn get fieldTs => text().map(const FieldTsConverter())();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get updatedBy => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK ((left_date IS NULL) = (left_reason IS NULL))',
  ];
}

@UseRowClass(Weighing)
@TableIndex(name: 'weighings_animal_date', columns: {#animalId, #date})
@TableIndex(name: 'weighings_date', columns: {#date})
class Weighings extends Table {
  TextColumn get id => text()();
  TextColumn get farmId => text()();
  TextColumn get animalId => text()();
  TextColumn get date => text().map(const CalendarDateConverter())();
  RealColumn get kg => real().check(
    kg.isBiggerThanValue(0) & kg.isSmallerThanValue(Weighing.maxKg.toDouble()),
  )();
  RealColumn get kgLow => real().nullable()();
  RealColumn get kgHigh => real().nullable()();
  TextColumn get source =>
      text().map(const CodeConverter(WeighingSource.values))();
  TextColumn get photoId => text().nullable()();
  TextColumn get measurements =>
      text().map(const JsonTextConverter(Measurements.fromJson)).nullable()();
  TextColumn get modelVersion => text().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get createdBy => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (source <> 'photo' OR "
        '(kg_low IS NOT NULL AND kg_high IS NOT NULL))',
    'CHECK (kg_low IS NULL OR kg_low <= kg)',
    'CHECK (kg_high IS NULL OR kg_high >= kg)',
  ];
}

@UseRowClass(Photo)
@TableIndex(name: 'photos_animal', columns: {#animalId})
class Photos extends Table {
  TextColumn get id => text()();
  TextColumn get farmId => text()();
  TextColumn get animalId => text()();
  TextColumn get storagePath => text().nullable()();
  DateTimeColumn get takenAt => dateTime()();
  TextColumn get kind => text().map(const CodeConverter(PhotoKind.values))();
  IntColumn get width => integer()();
  IntColumn get height => integer()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  /// Only on this phone.
  TextColumn get localPath => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@UseRowClass(HayConfig)
class HayConfigs extends Table {
  TextColumn get farmId => text()();
  IntColumn get daysOnHay =>
      integer().check(daysOnHay.isBetweenValues(0, 366))();
  TextColumn get feedingFrom =>
      text().map(const CalendarDateConverter()).nullable()();
  RealColumn get stockT => real().check(stockT.isBiggerOrEqualValue(0))();
  TextColumn get stockDate =>
      text().map(const CalendarDateConverter()).nullable()();
  IntColumn get baleKg =>
      integer().nullable().check(baleKg.isBetweenValues(1, 2000))();
  IntColumn get frostPercent =>
      integer().check(frostPercent.isBetweenValues(0, 100))();
  TextColumn get norms =>
      text().map(const JsonTextConverter(HayNorms.fromJson))();
  TextColumn get fieldTs => text().map(const FieldTsConverter())();

  @override
  String get tableName => 'hay_config';

  @override
  Set<Column> get primaryKey => {farmId};
}

/// Changes that wait to be sent. Only on this phone.
@UseRowClass(Op)
@TableIndex(name: 'ops_entity', columns: {#entityId})
class Ops extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get opId => text().unique()();
  TextColumn get entity => text().map(const CodeConverter(OpEntity.values))();
  TextColumn get entityId => text()();
  TextColumn get patch => text().map(const JsonMapConverter())();
  DateTimeColumn get clientTs => dateTime()();
  TextColumn get deviceId => text()();
  TextColumn get status => text().map(const CodeConverter(OpStatus.values))();
  TextColumn get error => text().nullable()();
}

/// This phone and how far it has synced. One row.
class SyncStates extends Table {
  IntColumn get id =>
      integer().withDefault(const Constant(1)).check(id.equals(1))();
  TextColumn get deviceId => text()();

  /// The farm whose data is on this phone.
  TextColumn get farmId => text()();

  /// Null until the farm is created on the server or joined by code.
  TextColumn get userId => text().nullable()();
  IntColumn get serverSeq => integer().withDefault(const Constant(0))();
  DateTimeColumn get lastSyncAt => dateTime().nullable()();

  @override
  String get tableName => 'sync_state';

  @override
  Set<Column> get primaryKey => {id};
}
