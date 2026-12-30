import 'package:flutter/material.dart';

import '../games/pachisi/pachisi_engine.dart';
import 'board_theme.dart';
import 'race_board.dart';

/// The Pachisi cross, stitched on cloth. Waiting pieces rest beside their arm.
class PachisiBoardView extends StatelessWidget {
  const PachisiBoardView({
    super.key,
    required this.look,
    required this.seats,
    required this.tokens,
    this.turn,
    this.movable = const {},
    this.onToken,
    this.walking = false,
  });

  final BoardLook look;
  final List<Seat> seats;
  final List<List<int>> tokens;
  final int? turn;
  final Set<int> movable;
  final ValueChanged<int>? onToken;
  final bool walking;

  @override
  Widget build(BuildContext context) => RaceBoard(
    cells: PachisiBoard.size + 1.0,
    painter: _PachisiPainter(look, turn),
    position: (player, token, progress) {
      final (r, c) = PachisiBoard.position(player, token, progress);
      return (r + 0.5, c + 0.5);
    },
    seats: seats,
    tokens: tokens,
    turn: turn,
    movable: movable,
    onToken: onToken,
    walking: walking,
    tokenScale: 1.5,
  );
}

class _PachisiPainter extends CustomPainter {
  const _PachisiPainter(this.look, this.turn);

  final BoardLook look;
  final int? turn;

  @override
  void paint(Canvas canvas, Size size) {
    // Half a square of cloth shows round the cross.
    final cell = size.width / (PachisiBoard.size + 1);
    final cloth = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(cell * 0.9),
    );
    canvas.drawRRect(cloth, Paint()..color = look.ground);
    // A running stitch round the hem.
    final hem = Path()..addRRect(cloth.deflate(cell * 0.25));
    final thread = Paint()
      ..color = look.line.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell * 0.09
      ..strokeCap = StrokeCap.round;
    for (final metric in hem.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += cell * 0.7) {
        canvas.drawPath(metric.extractPath(at, at + cell * 0.38), thread);
      }
    }

    canvas
      ..save()
      ..translate(cell / 2, cell / 2);

    // Resting places, one beside each arm.
    for (var p = 0; p < RaceState.players; p++) {
      final (r1, c1) = PachisiBoard.position(p, 0, PachisiBoard.waiting);
      final (r2, c2) = PachisiBoard.position(p, 3, PachisiBoard.waiting);
      final pad = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset((c1 + c2) / 2 * cell, (r1 + r2) / 2 * cell),
          width: cell * 4.6,
          height: cell * 4.6,
        ),
        Radius.circular(cell * 1.3),
      );
      canvas.drawRRect(pad, Paint()..color = ludoColors[p]);
      canvas.drawRRect(pad.deflate(cell * 0.42), Paint()..color = look.paper);
      if (p == turn) {
        canvas.drawRRect(
          pad.inflate(cell * 0.34),
          Paint()
            ..color = look.line
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.22,
        );
      }
    }

    final grid = Paint()
      ..color = look.ground
      ..style = PaintingStyle.stroke
      ..strokeWidth = cell * 0.07;
    void square((int, int) at, Color color, {Color? cross}) {
      final (r, c) = at;
      final box = Rect.fromLTWH(c * cell, r * cell, cell, cell);
      canvas.drawRect(box, Paint()..color = color);
      if (cross != null) {
        final mark = Paint()
          ..color = cross
          ..strokeWidth = cell * 0.12
          ..strokeCap = StrokeCap.round;
        final inner = box.deflate(cell * 0.2);
        canvas
          ..drawLine(inner.topLeft, inner.bottomRight, mark)
          ..drawLine(inner.topRight, inner.bottomLeft, mark);
      }
      canvas.drawRect(box, grid);
    }

    for (var i = 0; i < PachisiBoard.ring; i++) {
      final tip = i % 17 == 0;
      square(
        PachisiBoard.ringCell(i),
        tip ? ludoColors[i ~/ 17] : look.paper,
        cross: !PachisiBoard.isCastle(i)
            ? null
            : (tip ? look.paper : look.ground),
      );
    }
    for (var p = 0; p < RaceState.players; p++) {
      for (var step = 0; step < PachisiBoard.ringStart; step++) {
        square(
          PachisiBoard.armCell(p, step),
          Color.lerp(ludoColors[p], look.paper, 0.35)!,
        );
      }
    }

    // Charkoni: the middle, split between the four players.
    final middle = Offset(9.5 * cell, 9.5 * cell);
    final bl = Offset(8 * cell, 11 * cell);
    final br = Offset(11 * cell, 11 * cell);
    final tr = Offset(11 * cell, 8 * cell);
    final tl = Offset(8 * cell, 8 * cell);
    final sides = [(bl, br), (br, tr), (tr, tl), (tl, bl)];
    for (var p = 0; p < RaceState.players; p++) {
      final (a, b) = sides[p];
      final wedge = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(middle.dx, middle.dy)
        ..close();
      canvas
        ..drawPath(wedge, Paint()..color = ludoColors[p])
        ..drawPath(wedge, grid);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PachisiPainter old) =>
      old.look != look || old.turn != turn;
}
