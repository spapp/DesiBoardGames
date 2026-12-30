import 'dart:math';

import 'package:flutter/material.dart';

import 'art.dart';

/// Draws in a square where the piece's centre is (0, 0) and its edge is 1.
abstract class _UnitPainter extends CustomPainter {
  const _UnitPainter();

  void draw(Canvas c);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.shortestSide / 2);
    draw(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) =>
      oldDelegate.runtimeType != runtimeType;
}

Paint _fill(int color) => Paint()..color = Color(color);

Paint _stroke(int color, double width) => Paint()
  ..color = Color(color)
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

void _oval(Canvas c, double x, double y, double rx, double ry, Paint p) =>
    c.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
      p,
    );

/// A Ludo pawn: a turned, lacquered peg with the player's shape on its head.
class PawnPainter extends _UnitPainter {
  const PawnPainter(this.player, {this.shadow = true});

  /// 0 red, 1 green, 2 yellow, 3 blue.
  final int player;
  final bool shadow;

  @override
  void draw(Canvas c) {
    final paint = playerPaints[player];
    if (shadow) _oval(c, 0, 0.6, 0.68, 0.28, _fill(0x44000000));
    c.translate(0, 0.46);
    final lacquer = Paint()
      ..shader = LinearGradient(
        colors: [paint.light, paint.color, paint.dark],
        stops: const [0, 0.35, 1],
      ).createShader(const Rect.fromLTRB(-0.6, -1.4, 0.6, 0.4));
    final outline = pen(paint.dark, 0.13);
    final body = Path()
      ..moveTo(-0.62, 0.14)
      ..quadraticBezierTo(-0.22, -0.2, -0.2, -0.6)
      ..lineTo(0.2, -0.6)
      ..quadraticBezierTo(0.22, -0.2, 0.62, 0.14)
      ..quadraticBezierTo(0, 0.52, -0.62, 0.14)
      ..close();
    const head = Offset(0, -0.86);
    c
      ..drawPath(body, outline)
      ..drawPath(body, lacquer)
      ..drawCircle(head, 0.5, outline)
      ..drawCircle(head, 0.5, lacquer)
      ..drawCircle(head, 0.34, fill(paint.dark));
    playerShape(c, player, head, 0.25, const Color(0xFFFFF8E8));
    final band = Path()
      ..moveTo(-0.5, 0.1)
      ..quadraticBezierTo(0, 0.38, 0.5, 0.1);
    c.drawPath(band, pen(Room.brass, 0.08));
    _oval(c, -0.2, -1.14, 0.15, 0.08, _fill(0xB3FFFFFF));
  }

  @override
  bool shouldRepaint(covariant PawnPainter oldDelegate) =>
      oldDelegate.player != player || oldDelegate.shadow != shadow;
}

/// A bone die with red ones and fours, as Indian dice have.
class DiePainter extends CustomPainter {
  const DiePainter(this.value);

  final int value;

  static const _spots = {
    1: [(0.0, 0.0)],
    2: [(-1.0, -1.0), (1.0, 1.0)],
    3: [(-1.0, -1.0), (0.0, 0.0), (1.0, 1.0)],
    4: [(-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0)],
    5: [(-1.0, -1.0), (1.0, -1.0), (0.0, 0.0), (-1.0, 1.0), (1.0, 1.0)],
    6: [
      (-1.0, -1.0), (1.0, -1.0), (-1.0, 0.0), //
      (1.0, 0.0), (-1.0, 1.0), (1.0, 1.0),
    ],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final s = min(size.width, size.height);
    final rect = Offset.zero & Size(s, s);
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(s * 0.2));
    canvas
      ..drawRRect(
        shape.shift(Offset(0, s * 0.1)),
        fill(const Color(0xFFB98B4E)),
      )
      ..drawRRect(
        shape,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFFDF4), Color(0xFFEAD9B4)],
          ).createShader(rect),
      );
    final red = value == 1 || value == 4;
    for (final (x, y) in _spots[value]!) {
      canvas.drawCircle(
        Offset(s / 2 + x * s * 0.26, s / 2 + y * s * 0.26),
        s * (value == 1 ? 0.14 : 0.095),
        fill(red ? const Color(0xFFD4351C) : const Color(0xFF3A1408)),
      );
    }
  }

  @override
  bool shouldRepaint(DiePainter old) => old.value != value;
}

/// A cowrie shell, mouth up (open, toothed) or mouth down (a smooth back).
class CowriePainter extends _UnitPainter {
  const CowriePainter({required this.up});

  final bool up;

  @override
  void draw(Canvas c) {
    const dark = 0xFF4A3324;
    _oval(c, 0.03, 0.1, 0.66, 0.92, _fill(0x44000000));
    _oval(c, 0, 0, 0.66, 0.92, _fill(dark));
    if (!up) {
      _oval(c, 0, 0, 0.58, 0.84, _fill(0xFFC98F56));
      _oval(c, 0, 0.02, 0.4, 0.64, _fill(0xFFA86C3A));
      _oval(c, -0.16, -0.34, 0.13, 0.2, _fill(0xFFF0CFA2));
      return;
    }
    _oval(c, 0, 0, 0.58, 0.84, _fill(0xFFFFF6E3));
    _oval(c, 0, 0, 0.15, 0.68, _fill(dark));
    for (var i = -3; i <= 3; i++) {
      final y = i * 0.18;
      final reach = 0.33 - i.abs() * 0.03;
      c
        ..drawLine(Offset(-reach, y), Offset(-0.08, y), _stroke(dark, 0.055))
        ..drawLine(Offset(0.08, y), Offset(reach, y), _stroke(dark, 0.055));
    }
  }

  @override
  bool shouldRepaint(covariant CowriePainter oldDelegate) =>
      oldDelegate.up != up;
}
