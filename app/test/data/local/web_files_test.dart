import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The files in `web/` are downloaded by hand. A package update leaves the old
// ones there, and then the database breaks in browsers only.
void main() {
  test('the database files in web/ are for the locked versions', () {
    final lock = File('pubspec.lock').readAsStringSync();
    String locked(String package) =>
        RegExp('\n  $package:\n(?:    .*\n)*?    version: "(.+)"')
            .firstMatch(lock)![1]!;

    expect(
      {'drift': locked('drift'), 'sqlite3': locked('sqlite3')},
      {'drift': '2.36.0', 'sqlite3': '3.9.4'},
      reason:
          'Download the files for the new versions, then change the versions '
          'in this test:\n'
          'https://github.com/simolus3/drift/releases/download/drift-<version>/drift_worker.js\n'
          'https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-<version>/sqlite3.wasm',
    );
  });
}
