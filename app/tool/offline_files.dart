import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Tells the service worker of a web build which files to keep, so that the
/// app opens without a network. `make build-web` runs it:
///
/// ```sh
/// dart run tool/offline_files.dart build/web
/// ```
void main(List<String> args) => writeOfflineFiles(Directory(args.single));

/// Puts the list into `service_worker.js`, see `web/service_worker.js`.
void writeOfflineFiles(Directory site) {
  const place = 'const files = {};';
  final worker = File('${site.path}/service_worker.js');
  final code = worker.readAsStringSync();
  if (!code.contains(place)) throw StateError('No "$place" in $worker');
  final list = const JsonEncoder.withIndent('  ').convert(offlineFiles(site));
  worker.writeAsStringSync(code.replaceFirst(place, 'const files = $list;'));
}

/// The files the app needs, by path from [site], each with its hash as in the
/// `integrity` attribute of HTML.
Map<String, String> offlineFiles(Directory site) {
  final files = {
    for (final file in site.listSync(recursive: true).whereType<File>())
      file.path.substring(site.path.length + 1).replaceAll(r'\', '/'): file,
  };
  return {
    for (final path in files.keys.toList()..sort())
      if (!_notNeeded.any(path.contains))
        path:
            'sha256-${base64.encode(sha256.convert(files[path]!.readAsBytesSync()).bytes)}',
  };
}

/// A new file of the build is kept until it is added here.
final _notNeeded = [
  // `web/flutter_bootstrap.js` chooses one engine for all browsers.
  RegExp(r'^canvaskit/(?!canvaskit\.(js|wasm)$)'),
  // The licences, 1.4 MB, are not shown anywhere.
  RegExp(r'^assets/NOTICES$'),
  // The phone takes it when the app is put on the home screen.
  RegExp('^icons/'),
  RegExp(r'^(\.last_build_id|version\.json)$'),
  RegExp(r'^flutter\.js(\.map)?$'),
  RegExp(r'^(flutter_)?service_worker\.js$'),
];
