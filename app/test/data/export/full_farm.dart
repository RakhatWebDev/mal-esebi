import 'package:app/data/local/rows.dart';
import 'package:app/data/schema/app_database.dart';
import 'package:app/domain/models/models.dart';
import 'package:drift/drift.dart';

String _id(int number) =>
    '01941f00-0000-7000-8000-${'$number'.padLeft(12, '0')}';

final farmId = _id(1);
final cowId = _id(10);

/// Rows of every table by its name, as SQLite has them.
Future<Map<String, List<Map<String, dynamic>>>> allRows(AppDatabase db) async =>
    {
      for (final table in db.allTables)
        table.actualTableName: [
          for (final row
              in await db
                  .customSelect('SELECT * FROM ${table.actualTableName}')
                  .get())
            row.data,
        ],
    };

/// Fills a new database so that every column of every table has a value in at
/// least one row. [connected] is a phone whose farm is on the server.
Future<void> fillFarm(AppDatabase db, {bool connected = false}) async {
  final at = DateTime.utc(2026, 12, 25, 3, 10, 0, 123);
  final deviceId = _id(2);
  final userId = _id(3);

  final cow = Animal(
    id: cowId,
    farmId: farmId,
    tag: '0412',
    tagTemp: true,
    oldTags: ['0399', '0,400'],
    species: Species.cattle,
    sex: Sex.female,
    breed: 'әулиекөл',
    birthDate: CalendarDate(2021, 10, 20),
    birthApprox: true,
    motherTag: '0077',
    sireTag: 'Буран',
    sireNo: 'KZ-7788',
    inzh: 'KZL112345678',
    registeredDate: CalendarDate(2021, 10, 30),
    ibsprNo: 'KZ-9911',
    dueDate: CalendarDate(2027, 3, 1),
    purchaseDate: CalendarDate(2022, 5, 1),
    breedingStatus: 'elite',
    photoId: _id(30),
    avatar: '<svg xmlns="http://www.w3.org/2000/svg"/>',
    notes: 'Хромает, "левая" нога\nсмотрел ветеринар',
    tagConflict: true,
    fieldTs: {'tag': at, 'notes': at.add(const Duration(days: 1))},
    updatedAt: at,
    updatedBy: userId,
  );
  final example = Animal(
    id: _id(11),
    farmId: farmId,
    tag: '7',
    species: Species.sheep,
    sex: Sex.male,
    isExample: true,
    updatedAt: at,
  );
  final sold = Animal(
    id: _id(13),
    farmId: farmId,
    tag: '0300',
    species: Species.cattle,
    sex: Sex.male,
    leftDate: CalendarDate(2026, 12, 1),
    leftReason: LeftReason.sold,
    salePrice: 450000,
    updatedAt: at,
  );
  final deleted = Animal(
    id: _id(12),
    farmId: farmId,
    tag: '0412',
    species: Species.cattle,
    sex: Sex.male,
    deletedAt: at,
    updatedAt: at,
  );
  await db.batch((batch) {
    batch
      ..insert(
        db.farms,
        Farm(
          id: farmId,
          name: 'Ферма «Ақ бас»',
          region: 'ЗКО',
          joinCode: 'ABC234',
          settings: const FarmSettings(calfUntilMonths: 10),
          fieldTs: {'settings.calf_until_months': at},
          createdAt: at,
        ).toRow(),
      )
      ..insert(
        db.farmMembers,
        FarmMembersCompanion.insert(
          farmId: farmId,
          userId: userId,
          role: MemberRole.owner,
          displayName: const Value('Асан'),
          createdAt: at,
        ),
      )
      ..insertAll(db.animals, [
        for (final animal in [cow, example, sold, deleted]) animal.toRow(),
      ])
      ..insertAll(db.weighings, [
        Weighing(
          id: _id(20),
          farmId: farmId,
          animalId: cow.id,
          date: CalendarDate(2026, 12, 1),
          kg: 512.5,
          source: WeighingSource.scale,
          createdAt: at,
        ).toRow(),
        Weighing(
          id: _id(21),
          farmId: farmId,
          animalId: cow.id,
          date: CalendarDate(2026, 12, 20),
          kg: 500,
          kgLow: 460,
          kgHigh: 540.5,
          source: WeighingSource.photo,
          photoId: _id(30),
          measurements: const Measurements(
            bodyLengthCm: 151.5,
            distanceM: 2.8,
            angleDeg: 6,
            depthValidRatio: 0.91,
            framesUsed: 3,
            quality: 0.87,
          ),
          modelVersion: 'v1',
          deletedAt: at,
          createdAt: at,
          createdBy: userId,
        ).toRow(),
      ])
      ..insert(
        db.photos,
        PhotosCompanion.insert(
          id: _id(30),
          farmId: farmId,
          animalId: cow.id,
          storagePath: const Value('farm/cow/photo.jpg'),
          takenAt: at,
          kind: PhotoKind.side,
          width: 1600,
          height: 1200,
          deletedAt: Value(at),
          localPath: const Value('photos/30.jpg'),
        ),
      )
      ..insert(
        db.hayConfigs,
        HayConfig(
          farmId: farmId,
          daysOnHay: 200,
          winters: {CalendarDate(2026, 11, 1): 180},
          stockT: 310.5,
          stockDate: CalendarDate(2026, 12, 20),
          baleKg: 250,
          frost: {CalendarDate(2026, 12, 20): 20},
          norms: HayNorms(
            changes: {
              AnimalGroup.cow: {CalendarDate(2026, 12, 20): 11.5},
            },
          ),
          fieldTs: {'stock_t': at, 'norms.cow@2026-12-20': at},
        ).toRow(),
      )
      // Accepted changes are gone from the queue, so it does not start at 1.
      ..insertAll(db.ops, [
        OpsCompanion.insert(
          seq: const Value(41),
          opId: _id(41),
          entity: OpEntity.animals,
          entityId: cow.id,
          patch: {'tag': '0412', 'birth_date': null, 'birth_approx': true},
          clientTs: at,
          deviceId: deviceId,
          status: OpStatus.failed,
          error: const Value('invalid'),
        ),
        OpsCompanion.insert(
          seq: const Value(42),
          opId: _id(42),
          entity: OpEntity.hayConfig,
          entityId: farmId,
          patch: {
            'stock_t': 310.5,
            'norms': {'cow@2026-12-20': 11.5},
          },
          clientTs: at,
          deviceId: deviceId,
          status: OpStatus.pending,
        ),
      ])
      ..insert(
        db.syncStates,
        SyncStatesCompanion.insert(
          deviceId: deviceId,
          farmId: farmId,
          userId: Value(connected ? userId : null),
          serverSeq: Value(connected ? 57 : 0),
          lastSyncAt: Value(connected ? at : null),
        ),
      );
  });
}
