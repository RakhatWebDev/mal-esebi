import '../schema/app_database.dart';
import 'open_connection.dart';

/// Opens the database of this phone or browser.
///
/// In a browser the first query throws `NoStorageException` when there is
/// nowhere to keep the herd, and `StorageFailedException` when the database has
/// not started this time.
AppDatabase openAppDatabase() => AppDatabase(openConnection());
