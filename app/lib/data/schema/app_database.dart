import 'package:drift/drift.dart';

import '../../domain/models/models.dart';
import 'converters.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// The database on the phone. Screens read only from it, never from the network.
@DriftDatabase(
  tables: [
    Farms,
    FarmMembers,
    Animals,
    Weighings,
    Photos,
    HayConfigs,
    Ops,
    SyncStates,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 2;

  // Each step makes the latest tables, so when a table changes again, the
  // columns that its older steps do not know must be added to them.
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.alterTable(
          TableMigration(
            animals,
            newColumns: [
              animals.tagTemp,
              animals.oldTags,
              animals.sireTag,
              animals.sireNo,
              animals.registeredDate,
              animals.ibsprNo,
              animals.dueDate,
              animals.leftDate,
              animals.leftReason,
              animals.salePrice,
            ],
            columnTransformer: {
              animals.tagTemp: const Constant(false),
              animals.oldTags: const Constant('[]'),
            },
          ),
        );
        await m.alterTable(
          TableMigration(
            hayConfigs,
            newColumns: [
              hayConfigs.feedingFrom,
              hayConfigs.stockDate,
              hayConfigs.baleKg,
              hayConfigs.frostPercent,
            ],
            columnTransformer: {hayConfigs.frostPercent: const Constant(0)},
          ),
        );
        // The old app dropped the new fields from the rows it had pulled, and
        // the server does not send a row twice. So all of them are pulled again.
        await update(syncStates)
            .write(const SyncStatesCompanion(serverSeq: Value(0)));
      }
    },
  );
}
