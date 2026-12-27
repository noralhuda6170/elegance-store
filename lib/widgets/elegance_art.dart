import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

// The soft waves and leaf branches behind the product, drawn in code.
class EleganceArt extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final wave = Paint()..color = sand.withAlpha(55);
    canvas.drawPath(
      Path()
        ..moveTo(0, s.height * .55)
        ..cubicTo(s.width * .22, s.height * .6, s.width * .1, s.height * .9, s.width * .38, s.height)
        ..lineTo(0, s.height)
        ..close(),
      wave,
    );
    canvas.drawPath(
      Path()
        ..moveTo(s.width, s.height * .4)
        ..cubicTo(s.width * .72, s.height * .65, s.width * 1.02, s.height * .75, s.width * .94, s.height)
        ..lineTo(s.width, s.height)
        ..close(),
      wave,
    );
    _branch(canvas, Offset(0, s.height * .68), 1);
    _branch(canvas, Offset(s.width, s.height * .46), -1);
  }

  // A curved stem with leaves; side is 1 from the left edge, -1 from the right.
  void _branch(Canvas canvas, Offset start, double side) {
    final line = Paint()
      ..color = tan.withAlpha(130)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.save();
    canvas.translate(start.dx, start.dy);
    canvas.scale(side, 1);
    canvas.drawPath(Path()..quadraticBezierTo(30, -10, 48, -70), line);
    for (final (x, y, angle) in const [
      (14.0, -6.0, -.1),
      (24.0, -18.0, -1.7),
      (33.0, -32.0, -.3),
      (40.0, -45.0, -1.9),
      (44.0, -58.0, -.6),
      (48.0, -70.0, -1.3),
    ]) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      final leaf = Path()
        ..quadraticBezierTo(14, -11, 30, 0)
        ..quadraticBezierTo(14, 11, 0, 0);
      canvas.drawPath(leaf, Paint()..color = sand.withAlpha(70));
      canvas.drawPath(leaf, line);
      canvas.drawLine(Offset.zero, const Offset(24, 0), line);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(EleganceArt old) => false;
}

// The crown above the store name.
class Crown extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()..color = tan;
    canvas.drawPath(
      Path()
        ..moveTo(3, s.height)
        ..lineTo(0, 2)
        ..lineTo(s.width * .3, s.height * .55)
        ..lineTo(s.width * .5, 0)
        ..lineTo(s.width * .7, s.height * .55)
        ..lineTo(s.width, 2)
        ..lineTo(s.width - 3, s.height)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(Crown old) => false;
}
