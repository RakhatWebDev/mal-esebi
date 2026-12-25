import 'package:material_ui/material_ui.dart';

import '../../domain/models/models.dart';
import 'theme.dart';

/// A drawn face that helps to tell animals apart in a list.
///
/// Made from the id alone, so one animal looks the same on every phone.
class AnimalAvatar extends StatelessWidget {
  const AnimalAvatar({
    super.key,
    required this.id,
    required this.species,
    this.size = 44,
  });

  final String id;
  final Species species;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _AvatarPainter(AvatarLook.of(id, species), species),
    ),
  );
}

/// The parts of the drawing that differ between animals, in a square of 44.
///
/// The same as `avatar()` in the prototype.
class AvatarLook {
  const AvatarLook._({required this.coat, required this.face});

  factory AvatarLook.of(String id, Species species) {
    var hash = 5381;
    for (final unit in id.codeUnits) {
      hash = (hash * 33 + unit) & 0xFFFFFFFF;
    }
    // `(hash >> shift) % count` of JavaScript, where a large hash is negative.
    // Written without `>>`, which gives other results in the browser.
    final signed = hash < 0x80000000 ? hash : hash - 0x100000000;
    int vary(int shift, int count) =>
        (signed / (1 << shift)).floor().remainder(count);
    return switch (species) {
      Species.cattle => AvatarLook._(
        coat: _coats[hash % _coats.length],
        face: _oval(
          y: 23 + vary(9, 3),
          radiusX: 8 + vary(3, 4),
          radiusY: 11 + vary(6, 3),
        ),
      ),
      Species.sheep => AvatarLook._(
        coat: const Color(0xFFD9D4C7),
        face: _oval(y: 26, radiusX: 6 + hash % 3, radiusY: 9),
      ),
    };
  }

  final Color coat;
  final Rect face;

  /// Red coats and a white head: Kazakh Whiteheaded cattle.
  static const _coats = [
    Color(0xFF9A4A2B),
    Color(0xFF7C3A22),
    Color(0xFFA8572F),
    Color(0xFF8B4226),
    Color(0xFFB0603A),
    Color(0xFF6F3420),
  ];

  static Rect _oval({
    required int y,
    required int radiusX,
    required int radiusY,
  }) => Rect.fromCenter(
    center: Offset(22, y.toDouble()),
    width: radiusX * 2,
    height: radiusY * 2,
  );
}

class _AvatarPainter extends CustomPainter {
  const _AvatarPainter(this.look, this.species);

  final AvatarLook look;
  final Species species;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 44);
    void circle(double x, double y, double radius, Color color) =>
        canvas.drawCircle(Offset(x, y), radius, Paint()..color = color);

    circle(22, 22, 22, look.coat);
    switch (species) {
      case Species.cattle:
        canvas.drawOval(look.face, Paint()..color = Colors.white);
        for (final x in [18.5, 25.5]) {
          circle(x, look.face.center.dy - 3, 1.6, AppColors.text);
        }
      case Species.sheep:
        for (final (x, y) in [(14.0, 18.0), (30.0, 18.0), (22.0, 14.0)]) {
          circle(x, y, 6, Colors.white);
        }
        canvas.drawOval(look.face, Paint()..color = const Color(0xFF3B3430));
        for (final x in [19.5, 24.5]) {
          circle(x, 24, 1.4, Colors.white);
        }
    }
  }

  @override
  bool shouldRepaint(_AvatarPainter old) =>
      old.look.coat != look.coat || old.look.face != look.face;
}
