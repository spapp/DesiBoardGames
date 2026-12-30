import 'dart:math';

import 'package:flutter/material.dart';

import '../games/snakes/snakes_engine.dart';
import 'art.dart';
import 'race_board.dart';

/// Snakes & Ladders painted like an old Moksha Patam cloth.
class SnakesBoardView extends StatelessWidget {
  const SnakesBoardView({
    super.key,
    required this.seats,
    required this.tokens,
    this.turn,
    this.movable = const {},
    this.onToken,
    this.walking = false,
  });

  final List<Seat> seats;
  final List<List<int>> tokens;
  final int? turn;
  final Set<int> movable;
  final ValueChanged<int>? onToken;
  final bool walking;

  static const _frame = 0.05;
  static const _cells = 10 / (1 - 2 * _frame);

  /// The way a token rides from one square to another, if it is on a snake or
  /// a ladder.
  static (double, double) Function(double)? ride(int from, int to) {
    if (SnakesBoard.snakes[from] == to) {
      return (t) => SnakesBoard.body(from, t);
    }
    if (SnakesBoard.ladders[from] == to) {
      return (t) => SnakesBoard.rungs(from, t);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => RaceBoard(
    cells: _cells,
    inset: _cells * _frame,
    painter: _SnakesPainter(
      DefaultTextStyle.of(context).style.fontFamily ?? 'Baloo2',
    ),
    position: (player, token, square) => SnakesBoard.position(player, square),
    seats: seats,
    tokens: tokens,
    turn: turn,
    movable: movable,
    onToken: onToken,
    walking: walking,
    tokenScale: 1,
    ride: ride,
  );
}

class _SnakesPainter extends CustomPainter {
  const _SnakesPainter(this.font);

  final String font;

  static const _red = Color(0xFF8E1D0D);
  static const _cream = Color(0xFFFFF0CF);
  static const _tiles = [
    Color(0xFFF3DFB2), Color(0xFFE8C27A), //
    Color(0xFFF0CDB0), Color(0xFFCFD2A4),
  ];
  static const _skins = [
    (Color(0xFF1F5E4A), Color(0xFFF4B400)),
    (Color(0xFF7A1F5C), Color(0xFFFFD9A0)),
    (Color(0xFF1E4E8C), Color(0xFFF5C9A8)),
    (Color(0xFFA33B12), Color(0xFFFFE08A)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width;
    final frame = side * SnakesBoardView._frame;
    final cell = (side - 2 * frame) / 10;
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(side * 0.02),
        ),
      )
      ..drawRect(Offset.zero & size, fill(_red));
    for (var i = 0; i < 40; i++) {
      final at = (i + 0.5) * side / 40;
      final color = i.isOdd ? const Color(0xFFF4B400) : _cream;
      for (final (spot, turn) in [
        (Offset(at, frame / 2), 0.0),
        (Offset(at, side - frame / 2), pi),
        (Offset(frame / 2, at), -pi / 2),
        (Offset(side - frame / 2, at), pi / 2),
      ]) {
        petals(
          canvas,
          spot,
          frame * 0.4,
          3,
          color,
          inner: 0.1,
          turn: turn - 2 * pi / 3,
        );
      }
    }
    canvas.translate(frame, frame);
    _squares(canvas, cell);
    final random = Random(3);
    // Age marks on the cloth.
    for (var i = 0; i < 600; i++) {
      canvas.drawCircle(
        Offset(random.nextDouble(), random.nextDouble()) * (cell * 10),
        random.nextDouble() * 2.2,
        fill(const Color(0x125A2A0A)),
      );
    }
    SnakesBoard.ladders.forEach((foot, top) => _ladder(canvas, cell, foot));
    for (final (i, head) in SnakesBoard.snakes.keys.indexed) {
      _snake(canvas, cell, head, _skins[i % _skins.length]);
    }
    canvas.restore();
  }

  void _squares(Canvas canvas, double cell) {
    for (var n = 1; n <= SnakesBoard.last; n++) {
      final (r, c) = SnakesBoard.position(0, n);
      final box = Rect.fromLTWH((c - 0.5) * cell, (r - 0.5) * cell, cell, cell);
      final tile = (n * 7 + (n - 1) ~/ 10 * 3) % 4;
      canvas
        ..drawRect(
          box,
          fill(n == SnakesBoard.last ? const Color(0xFFF4B400) : _tiles[tile]),
        )
        ..drawRect(box, pen(_red, cell * 0.04, cap: StrokeCap.butt));
      if (n % 9 == 4 || n % 13 == 6) {
        petals(
          canvas,
          box.center + Offset(cell * 0.1, cell * 0.12),
          cell * 0.24,
          6,
          const Color(0x528E1D0D),
          inner: 0.15,
        );
      }
      final number = TextPainter(
        text: TextSpan(
          text: '$n',
          style: TextStyle(
            fontFamily: font,
            fontSize: cell * 0.29,
            height: 1,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF5A1408),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      number.paint(canvas, box.topLeft + Offset(cell * 0.07, cell * 0.06));
      number.dispose();
    }
  }

  void _ladder(Canvas canvas, double cell, int foot) {
    Offset at(double t) {
      final (r, c) = SnakesBoard.rungs(foot, t);
      return Offset(c * cell, r * cell);
    }

    final a = at(0);
    final b = at(1);
    final length = (b - a).distance / cell;
    final way = (b - a) / (b - a).distance;
    final across = Offset(-way.dy, way.dx) * (cell * 0.17);
    for (var s = 0.4; s < length; s += 0.42) {
      final rung = at(s / length);
      canvas.drawLine(
        rung - across,
        rung + across,
        pen(const Color(0xFF7A5312), cell * 0.1),
      );
    }
    for (final edge in [across, -across]) {
      canvas
        ..drawLine(
          a + edge,
          b + edge,
          pen(const Color(0xFF5E420F), cell * 0.15),
        )
        ..drawLine(
          a + edge,
          b + edge,
          pen(const Color(0xFFD9B45A), cell * 0.09),
        );
      // Joints of the bamboo.
      for (var s = 0.3; s < length; s += 0.8) {
        canvas.drawCircle(
          at(s / length) + edge,
          cell * 0.065,
          fill(const Color(0xFF8F6A1E)),
        );
      }
    }
  }

  void _snake(Canvas canvas, double cell, int head, (Color, Color) skin) {
    const outline = Color(0xFF2A0D06);
    final (body, spots) = skin;
    Offset at(double t) {
      final (r, c) = SnakesBoard.body(head, t);
      return Offset(c * cell, r * cell);
    }

    for (final (width, color) in [(0.4, outline), (0.33, body)]) {
      for (var i = 0; i <= 90; i++) {
        final t = i / 90;
        canvas.drawCircle(
          at(t),
          cell * width / 2 * (1 - 0.72 * pow(t, 1.6)),
          fill(color),
        );
      }
    }
    for (var i = 6; i < 86; i += 5) {
      final t = i / 90;
      canvas.drawCircle(at(t), cell * 0.075 * (1 - 0.6 * t), fill(spots));
    }
    final tip = at(0);
    final tongue = pen(const Color(0xFFC21F0E), cell * 0.045);
    canvas
      ..save()
      ..translate(tip.dx, tip.dy)
      ..rotate((tip - at(0.05)).direction)
      ..drawLine(Offset(cell * 0.2, 0), Offset(cell * 0.36, 0), tongue)
      ..drawLine(
        Offset(cell * 0.36, 0),
        Offset(cell * 0.44, -cell * 0.06),
        tongue,
      )
      ..drawLine(
        Offset(cell * 0.36, 0),
        Offset(cell * 0.44, cell * 0.06),
        tongue,
      )
      ..drawOval(
        ovalRect(Offset(cell * 0.02, 0), cell * 0.29, cell * 0.22),
        fill(outline),
      )
      ..drawOval(
        ovalRect(Offset(cell * 0.02, 0), cell * 0.25, cell * 0.185),
        fill(body),
      )
      ..drawOval(
        ovalRect(Offset(-cell * 0.1, 0), cell * 0.06, cell * 0.09),
        fill(spots),
      );
    for (final s in const [-1, 1]) {
      canvas
        ..drawCircle(
          Offset(cell * 0.08, s * cell * 0.1),
          cell * 0.055,
          fill(const Color(0xFFFFF6E0)),
        )
        ..drawCircle(
          Offset(cell * 0.09, s * cell * 0.1),
          cell * 0.028,
          fill(const Color(0xFF1A0803)),
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SnakesPainter old) => old.font != font;
}
