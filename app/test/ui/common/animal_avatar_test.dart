import 'package:app/domain/models/models.dart';
import 'package:app/ui/common/animal_avatar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../pump_app.dart';

void main() {
  // What avatar() of prototype/web/mal-esebi.html draws for these ids.
  const prototype = [
    ('a', 0xFFB0603A, 25, 8, 12, 7),
    ('01941f29-7c00-7000-8000-000000000001', 0xFF6F3420, 24, 10, 12, 8),
    ('0194a2b3-c4d5-7e6f-8a9b-0c1d2e3f4a5b', 0xFF7C3A22, 21, 5, 11, 7),
    ('019b5c3a-1f00-7abc-9def-112233445566', 0xFF7C3A22, 25, 8, 12, 7),
    ('019b5c3a-1f00-7abc-9def-112233445567', 0xFFA8572F, 25, 9, 12, 8),
    ('019b5c3a-1f00-7abc-9def-112233445568', 0xFF8B4226, 25, 9, 12, 6),
    ('ffffffff-ffff-7fff-bfff-ffffffffffff', 0xFFB0603A, 22, 8, 9, 7),
  ];

  Rect oval(num y, num rx, num ry) =>
      Rect.fromCenter(center: Offset(22, y + 0), width: rx * 2, height: ry * 2);

  for (final (id, coat, y, rx, ry, sheepRx) in prototype) {
    test('$id looks as in the prototype', () {
      final cow = AvatarLook.of(id, Species.cattle);
      expect(cow.coat, Color(coat));
      expect(cow.face, oval(y, rx, ry));

      final sheep = AvatarLook.of(id, Species.sheep);
      expect(sheep.coat, const Color(0xFFD9D4C7));
      expect(sheep.face, oval(26, sheepRx, 9));
    });
  }

  testWidgets('has the asked size and is not read aloud', (tester) async {
    await pumpWidgetInApp(
      tester,
      const AnimalAvatar(id: 'a', species: Species.cattle, size: 76),
    );
    expect(tester.getSize(find.byType(AnimalAvatar)), const Size(76, 76));
    expect(
      find.descendant(
        of: find.byType(AnimalAvatar),
        matching: find.byType(ExcludeSemantics),
      ),
      findsOneWidget,
    );
  });
}
