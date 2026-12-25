import 'package:material_ui/material_ui.dart';

/// Line icons of the bottom bar, the same as in the prototype.
enum AppIcons { today, herd, weigh, add, hay }

class AppIcon extends StatelessWidget {
  const AppIcon(
    this.icon, {
    super.key,
    this.size = 26,
    this.stroke = 1.8,
    required this.color,
  });

  final AppIcons icon;
  final double size;

  /// Line width in a square of 24.
  final double stroke;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _IconPainter(icon, stroke, color),
    ),
  );
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.icon, this.stroke, this.color);

  final AppIcons icon;
  final double stroke;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 24)
      ..drawPath(
        _paths[icon]!,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.icon != icon || old.stroke != stroke || old.color != color;

  static final _paths = {
    AppIcons.today: Path()
      ..addRRect(RRect.fromLTRBR(4, 5, 20, 20, const Radius.circular(2)))
      ..moveTo(4, 10)
      ..lineTo(20, 10)
      ..moveTo(9, 3)
      ..lineTo(9, 7)
      ..moveTo(15, 3)
      ..lineTo(15, 7),
    AppIcons.herd: Path()
      ..moveTo(5, 8)
      ..relativeCubicTo(-1.5, 0, -2.5, -1, -3, -2.5)
      ..moveTo(19, 8)
      ..relativeCubicTo(1.5, 0, 2.5, -1, 3, -2.5)
      ..moveTo(7, 7)
      ..lineTo(17, 7)
      ..lineTo(16, 16)
      ..arcToPoint(const Offset(8, 16), radius: const Radius.circular(4))
      ..close(),
    AppIcons.weigh: Path()
      ..moveTo(5, 20)
      ..lineTo(19, 20)
      ..lineTo(17.5, 8)
      ..lineTo(6.5, 8)
      ..close()
      ..moveTo(9, 8)
      ..arcToPoint(const Offset(15, 8), radius: const Radius.circular(3))
      ..moveTo(12, 12)
      ..lineTo(12, 15),
    AppIcons.add: Path()
      ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9))
      ..moveTo(12, 8)
      ..lineTo(12, 16)
      ..moveTo(8, 12)
      ..lineTo(16, 12),
    AppIcons.hay: Path()
      ..addRRect(RRect.fromLTRBR(3, 7, 21, 18, const Radius.circular(2)))
      ..moveTo(8, 7)
      ..lineTo(8, 18)
      ..moveTo(16, 7)
      ..lineTo(16, 18),
  };
}
