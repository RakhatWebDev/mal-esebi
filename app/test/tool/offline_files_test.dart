import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/offline_files.dart';

void main() {
  late Directory site;
  setUp(() => site = Directory.systemTemp.createTempSync('site'));
  tearDown(() => site.deleteSync(recursive: true));

  void write(String path, String content) => File('${site.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  test('lists what the app opens, with hashes', () {
    write('index.html', '');
    write('assets/assets/fonts/Inter-Regular.ttf', 'a');
    write('canvaskit/canvaskit.wasm', 'b');
    expect(offlineFiles(site), {
      'assets/assets/fonts/Inter-Regular.ttf':
          'sha256-ypeBEsobvcr6wjGzmiPcTaeG7/gUfE5yuYB3ha/uSLs=',
      'canvaskit/canvaskit.wasm':
          'sha256-PiPoFgA5WUoziU9lZOGxNIu9egCI1CxKy3PurtWcAJ0=',
      'index.html': 'sha256-47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=',
    });
  });

  test('leaves out what would only take traffic', () {
    for (final path in [
      '.last_build_id',
      'assets/NOTICES',
      'canvaskit/canvaskit.js.symbols',
      'canvaskit/chromium/canvaskit.wasm',
      'canvaskit/skwasm.wasm',
      'flutter.js',
      'flutter.js.map',
      'flutter_service_worker.js',
      'icons/Icon-512.png',
      'service_worker.js',
      'version.json',
    ]) {
      write(path, 'a');
    }
    expect(offlineFiles(site), isEmpty);
  });

  test('puts the list into the service worker', () {
    write('service_worker.js', 'const files = {};\nrun(files);\n');
    write('a.js', 'a');
    writeOfflineFiles(site);
    expect(
      File('${site.path}/service_worker.js').readAsStringSync(),
      'const files = {\n'
      '  "a.js": "sha256-ypeBEsobvcr6wjGzmiPcTaeG7/gUfE5yuYB3ha/uSLs="\n'
      '};\n'
      'run(files);\n',
    );
  });

  test('refuses a service worker without a place for the list', () {
    write('service_worker.js', 'run();\n');
    expect(() => writeOfflineFiles(site), throwsStateError);
  });
}
