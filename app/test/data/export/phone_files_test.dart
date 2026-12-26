import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:app/data/export/phone_files.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The app for Android and iPhone. The web version is checked in a browser, see
/// `test_web/backup.test.js`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Answers calls of a plugin the way the phone does.
  void phone(String channel, Object? Function(Map<Object?, Object?>) answer) {
    final methods = MethodChannel(channel);
    messenger.setMockMethodCallHandler(
      methods,
      (call) async => answer(call.arguments as Map<Object?, Object?>? ?? {}),
    );
    addTearDown(() => messenger.setMockMethodCallHandler(methods, null));
  }

  late Directory folder;
  setUp(() {
    folder = Directory.systemTemp.createTempSync();
    addTearDown(() => folder.deleteSync(recursive: true));
    phone('plugins.flutter.io/path_provider', (_) => folder.path);
  });

  Future<ShareOutcome> share() => const PhoneFiles().share(
    name: 'mal-esebi-2026-12-26.json',
    mimeType: 'application/json',
    bytes: utf8.encode('{"tag": "0412"}'),
  );

  test('shares a file under its name', () async {
    late String name, content;
    late Object? types;
    phone('dev.fluttercommunity.plus/share', (arguments) {
      final file = File(
        (arguments['paths']! as List<Object?>).single! as String,
      );
      name = file.uri.pathSegments.last;
      content = file.readAsStringSync();
      types = arguments['mimeTypes'];
      return 'com.whatsapp';
    });
    expect(await share(), ShareOutcome.shared);
    expect(name, 'mal-esebi-2026-12-26.json');
    expect(content, '{"tag": "0412"}');
    expect(types, ['application/json']);
  });

  test('knows when «Поделиться» was closed', () async {
    phone('dev.fluttercommunity.plus/share', (_) => '');
    expect(await share(), ShareOutcome.cancelled);
  });

  test('does not take an unknown answer for a saved file', () async {
    // What the plugin answers when the join code is shared meanwhile.
    phone(
      'dev.fluttercommunity.plus/share',
      (_) => 'dev.fluttercommunity.plus/share/unavailable',
    );
    expect(await share(), ShareOutcome.cancelled);
  });

  test('keeps the file of an open «Поделиться»', () async {
    final opened = Completer<File>();
    final sent = Completer<String>();
    phone('dev.fluttercommunity.plus/share', (arguments) {
      opened.complete(
        File((arguments['paths']! as List<Object?>).single! as String),
      );
      return sent.future;
    });
    final first = share();
    expect(await share(), ShareOutcome.cancelled);
    final file = await opened.future;
    expect(await share(), ShareOutcome.cancelled);
    expect(file.existsSync(), isTrue);
    sent.complete('com.whatsapp');
    expect(await first, ShareOutcome.shared);

    phone('dev.fluttercommunity.plus/share', (_) => throw StateError('no app'));
    await expectLater(share(), throwsA(anything));
    phone('dev.fluttercommunity.plus/share', (_) => 'com.whatsapp');
    expect(await share(), ShareOutcome.shared);
  });

  test('leaves one file on the phone, not one for every copy', () async {
    phone('dev.fluttercommunity.plus/share', (_) => 'com.whatsapp');
    await share();
    await share();
    final files = folder.listSync(recursive: true).whereType<File>();
    expect(files, hasLength(1));
  });
}
