import 'dart:math';

import 'package:flutter/material.dart';

/// Colours of the lamp-lit game room.
abstract final class Room {
  static const teak = Color(0xFF4A2012);
  static const teakDark = Color(0xFF1E0904);
  static const brass = Color(0xFFF2C75C);
  static const brassOld = Color(0xFFD9A441);
  static const brassEdge = Color(0xFF6A430F);
  static const ivory = Color(0xFFFFF4DC);
  static const ink = Color(0xFF2A1005);
  static const maroon = Color(0xFF7A1F1A);
}

/// One player's colour in three shades. The shape on each piece says the same
/// thing to anyone who cannot tell the colours apart.
class PlayerPaint {
  const PlayerPaint(this.color, this.dark, this.light);

  final Color color;
  final Color dark;
  final Color light;
}

/// Red, green, yellow, blue. Checked for red-, green- and blue-blind eyes.
const playerPaints = [
  PlayerPaint(Color(0xFFD4351C), Color(0xFF8E1D0D), Color(0xFFF58B72)),
  PlayerPaint(Color(0xFF085041), Color(0xFF032B22), Color(0xFF5DB39A)),
  PlayerPaint(Color(0xFFF4B400), Color(0xFF9A6B00), Color(0xFFFFE08A)),
  PlayerPaint(Color(0xFF3E8BFF), Color(0xFF17479A), Color(0xFFB5D3FF)),
];

Paint fill(Color color) => Paint()..color = color;

Paint pen(Color color, double width, {StrokeCap cap = StrokeCap.round}) =>
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = cap
      ..strokeJoin = StrokeJoin.round;

Rect ovalRect(Offset at, double rx, double ry) =>
    Rect.fromCenter(center: at, width: rx * 2, height: ry * 2);

void polygon(Canvas canvas, List<Offset> points, Paint paint) =>
    canvas.drawPath(Path()..addPolygon(points, true), paint);

/// A ring of pointed petals.
void petals(
  Canvas canvas,
  Offset at,
  double r,
  int count,
  Color color, {
  double inner = 0.35,
  double turn = 0,
}) {
  final petal = Path()
    ..moveTo(0, -r * inner)
    ..quadraticBezierTo(r * 0.34, -r * 0.62, 0, -r)
    ..quadraticBezierTo(-r * 0.34, -r * 0.62, 0, -r * inner);
  final paint = fill(color);
  for (var i = 0; i < count; i++) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(turn + i * 2 * pi / count)
      ..drawPath(petal, paint)
      ..restore();
  }
}

void rosette(Canvas canvas, Offset at, double r, Color a, Color b, Color c) {
  petals(canvas, at, r, 8, a, inner: 0.2);
  petals(canvas, at, r * 0.72, 8, b, inner: 0.15, turn: pi / 8);
  canvas.drawCircle(at, r * 0.2, fill(c));
}

/// The mango shape of Indian borders.
void paisley(Canvas canvas, Offset at, double size, Color color, double turn) {
  final path = Path()
    ..moveTo(0, 0.55)
    ..cubicTo(-0.75, 0.45, -0.6, -0.45, 0.05, -0.42)
    ..cubicTo(0.45, -0.4, 0.5, -0.8, 0.3, -1)
    ..cubicTo(0.95, -0.7, 0.8, 0.5, 0, 0.55)
    ..close();
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(turn)
    ..scale(size)
    ..drawPath(path, fill(color))
    ..restore();
}

/// Disc, triangle, diamond or square.
void playerShape(Canvas canvas, int player, Offset at, double r, Color color) {
  final paint = fill(color);
  switch (player) {
    case 0:
      canvas.drawCircle(at, r * 0.82, paint);
    case 1:
      polygon(canvas, [
        at + Offset(0, -r),
        at + Offset(r * 0.95, r * 0.72),
        at + Offset(-r * 0.95, r * 0.72),
      ], paint);
    case 2:
      polygon(canvas, [
        at + Offset(0, -r * 1.08),
        at + Offset(r * 0.95, 0),
        at + Offset(0, r * 1.08),
        at + Offset(-r * 0.95, 0),
      ], paint);
    default:
      canvas.drawRect(ovalRect(at, r * 0.78, r * 0.78), paint);
  }
}

/// Long, slightly wavy grain.
void wood(Canvas canvas, Rect box, Color light, Color dark, int seed) {
  final random = Random(seed);
  canvas
    ..save()
    ..clipRect(box)
    ..drawRect(
      box,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(light, dark, 0.15)!,
            light,
            Color.lerp(light, dark, 0.4)!,
          ],
        ).createShader(box),
    );
  for (var y = box.top; y < box.bottom; y += 3.2) {
    final from = y + random.nextDouble() * 3.2;
    final wave = 1 + random.nextDouble() * 3;
    final phase = random.nextDouble() * 9;
    final often = 0.008 + random.nextDouble() * 0.012;
    final grain = Path()..moveTo(box.left, from + sin(phase) * wave);
    for (var x = 8.0; x <= box.width + 8; x += 8) {
      grain.lineTo(box.left + x, from + sin(x * often + phase) * wave);
    }
    canvas.drawPath(
      grain,
      pen(
        dark.withValues(alpha: 0.12 + random.nextDouble() * 0.3),
        0.5 + random.nextDouble() * 1.1,
      ),
    );
  }
  canvas.restore();
}

Shader brassShader(Rect box, {bool upsideDown = false}) => LinearGradient(
  begin: upsideDown ? Alignment.bottomCenter : Alignment.topCenter,
  end: upsideDown ? Alignment.topCenter : Alignment.bottomCenter,
  colors: const [
    Color(0xFFFFE9A8),
    Color(0xFFD9A441),
    Color(0xFFA9741F),
    Color(0xFFE8BE62),
  ],
  stops: const [0, 0.35, 0.6, 1],
).createShader(box);
