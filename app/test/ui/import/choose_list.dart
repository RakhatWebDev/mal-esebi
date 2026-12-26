import 'dart:typed_data';

import 'package:app/data/export/phone_files.dart';
import 'package:app/data/fakes/fake_farm.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../form_actions.dart';
import '../pump_app.dart';

/// The files of the phone and the person who chooses one.
class ListFiles implements PhoneFiles {
  Uint8List? chosen;
  Object? problem;

  @override
  Future<ShareOutcome> share({
    required String name,
    required String mimeType,
    required Uint8List bytes,
  }) => throw UnimplementedError();

  @override
  Future<Uint8List?> choose() async =>
      problem == null ? chosen : throw problem!;
}

extension ChooseList on WidgetTester {
  /// Opens «Загрузить список» from «Добавить».
  Future<void> openImport(
    ListFiles files, {
    required FakeFarm farm,
    String language = 'ru',
    Size size = iPhonePro,
    double textScale = 1,
  }) async {
    await pumpApp(
      this,
      farm: farm,
      language: language,
      size: size,
      textScale: textScale,
      overrides: [phoneFilesProvider.overrideWithValue(files)],
    );
    await openTab(this, texts(language).tabAdd);
    await pressText(this, texts(language).importTitle);
  }

  /// Presses «Выбрать файл» and waits for the file to be read.
  Future<void> chooseList(ListFiles files, Uint8List? file) async {
    files.chosen = file;
    final button = find.byIcon(Icons.upload_file);
    await ensureVisible(button);
    await tap(button);
    await settleWork();
  }

  /// Reading and writing make pauses, after which no frame is asked for.
  Future<void> settleWork() async {
    for (var i = 0; i < 100; i++) {
      await pump(const Duration(milliseconds: 1));
    }
    await pumpAndSettle();
  }
}
