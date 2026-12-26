import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../ui/flutter_test_config.dart' as ui;

/// Lets the tests of this folder use the network and the real time.
Future<void> testExecutable(FutureOr<void> Function() testMain) {
  LiveTestWidgetsFlutterBinding.ensureInitialized();
  // The test binding answers every request with an error.
  HttpOverrides.global = null;
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return ui.testExecutable(testMain);
}
