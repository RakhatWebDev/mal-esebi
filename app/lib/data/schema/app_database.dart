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
  int get schemaVersion => 1;
}
