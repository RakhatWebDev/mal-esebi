import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// On an iPhone the cursor of Flutter fades in and out. For that the whole
/// screen is drawn again without a stop as long as the cursor is in a field,
/// and the phone gets warm and loses its charge.
void main() {
  test('the cursor does not fade in any field of the app', () {
    final field = RegExp(r'\bText(Form)?Field\(');
    final fading = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final options in file.readAsStringSync().split(field).skip(1))
            if (!options.contains('cursorOpacityAnimates: false')) file.path,
    ];
    expect(fading, isEmpty);
  });
}
