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
  int get schemaVersion => 3;

  /// Whether a newer version of the app has saved these records. This one does
  /// not open them: it would mark them with its own version, and the newer app
  /// would change the tables once more, over what is already in them.
  ///
  /// In a browser an error of a migration arrives as text, without its type.
  bool get savedByNewerApp => _savedByNewerApp;
  bool _savedByNewerApp = false;

  // Each step makes the latest tables, so when a table changes again, the
  // columns that its older steps do not know must be added to them.
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => _atOnce(m.createAll),
    onUpgrade: (m, from, to) => _atOnce(() async {
      if (from > to) {
        _savedByNewerApp = true;
        throw StateError('The records have version $from, the app has $to');
      }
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
      }
      if (from < 3) {
        await m.alterTable(
          TableMigration(
            hayConfigs,
            newColumns: [
              if (from < 2) ...[hayConfigs.stockDate, hayConfigs.baleKg],
              hayConfigs.winters,
              hayConfigs.frost,
            ],
            // Before them the first day on hay and the addition for frost had
            // no days. No screen could enter those, so there is nothing to keep.
            columnTransformer: {
              hayConfigs.winters: const Constant('{}'),
              hayConfigs.frost: const Constant('{}'),
            },
          ),
        );
        // The old app dropped the new fields from the rows it had pulled, and
        // the server does not send a row twice. So all of them are pulled again.
        await update(syncStates)
            .write(const SyncStatesCompanion(serverSeq: Value(0)));
      }
    }),
  );

  /// Saves the whole [change] with the new version, or nothing. A person may
  /// close the app at any moment, and with only a part of the tables it would
  /// not open again.
  Future<void> _atOnce(Future<void> Function() change) => transaction(() async {
    await change();
    await customStatement('PRAGMA user_version = $schemaVersion');
  });
}
