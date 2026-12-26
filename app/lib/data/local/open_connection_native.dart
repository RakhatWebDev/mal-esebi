import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'browser_storage.dart';

/// A file in the folder of the app.
QueryExecutor openConnection() => driftDatabase(name: databaseName);
