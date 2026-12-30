import 'dart:math';

import 'package:flutter/material.dart';

import '../games/ludo/ludo_engine.dart';
import 'art.dart';
import 'race_board.dart';

/// The Ludo board: festival lacquer in a beaded wooden frame.
class LudoBoardView extends StatelessWidget {
  const LudoBoardView({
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

  /// Tokens of the player whose turn it is that can be tapped.
  final Set<int> movable;
  final ValueChanged<int>? onToken;
  final bool walking;

  /// The frame takes this share of each side.
  static const _frame = 0.035;

  /// Squares across the whole picture, and across the frame alone.
  static const double cells = 15 / (1 - 2 * _frame);
  static const double inset = cells * _frame;

  /// The painted board on its own, for the 3D table.
  static const CustomPainter art = _LudoPainter();

  @override
  Widget build(BuildContext context) => RaceBoard(
    cells: cells,
    inset: inset,
    painter: art,
    overlay: turn == null
        ? null
        : TweenAnimationBuilder<double>(
            key: ValueKey(turn),
            tween: Tween(begin: 0, end: 1),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 260),
            builder: (context, t, _) =>
                CustomPaint(painter: _YardGlow(turn!, t)),
          ),
    position: LudoBoard.position,
    seats: seats,
    tokens: tokens,
    turn: turn,
    movable: movable,
    onToken: onToken,
    walking: walking,
  );
}

const _corners = [(0, 0), (0, 9), (9, 9), (9, 0)];

/// A bright ring round the yard of the player to move.
class _YardGlow extends CustomPainter {
  const _YardGlow(this.player, this.t);

  final int player;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = size.width * LudoBoardView._frame;
    final cell = (size.width - 2 * frame) / 15;
    final (r, c) = _corners[player];
    canvas.drawRect(
      Rect.fromLTWH(
        frame + c * cell,
        frame + r * cell,
        6 * cell,
        6 * cell,
      ).deflate(cell * 0.14),
      pen(
        const Color(0xFFFFF8E0).withValues(alpha: t),
        cell * 0.2,
        cap: StrokeCap.square,
      ),
    );
  }

  @override
  bool shouldRepaint(_YardGlow old) => old.player != player || old.t != t;
}

class _LudoPainter extends CustomPainter {
  const _LudoPainter();

  static const _paper = Color(0xFFFFF4DC);
  static const _gold = Color(0xFFF2C75C);
  static const _line = Color(0xFFB98B4E);

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.width;
    final frame = side * LudoBoardView._frame;
    final cell = (side - 2 * frame) / 15;
    canvas
      ..save()
      ..clipRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(side * 0.04),
        ),
      );
    wood(canvas, Offset.zero & size, Room.maroon, const Color(0xFF3E0B08), 4);
    for (var i = 0; i < 30; i++) {
      final at = frame / 2 + (i + 0.5) * (side - frame) / 30;
      for (final bead in [
        Offset(at, frame / 2),
        Offset(at, side - frame / 2),
        Offset(frame / 2, at),
        Offset(side - frame / 2, at),
      ]) {
        canvas.drawCircle(bead, frame * 0.2, fill(_gold));
      }
    }
    canvas
      ..translate(frame, frame)
      ..drawRect(Rect.fromLTWH(0, 0, 15 * cell, 15 * cell), fill(_paper));
    _track(canvas, cell);
    for (var p = 0; p < LudoBoard.players; p++) {
      _yard(canvas, cell, p);
    }
    _home(canvas, cell);
    canvas.restore();
  }

  void _track(Canvas canvas, double cell) {
    final grid = pen(_line, cell * 0.05, cap: StrokeCap.butt);
    Rect square(num row, num col) =>
        Rect.fromLTWH(col * cell, row * cell, cell, cell);
    for (final (i, (r, c)) in LudoBoard.path.indexed) {
      if (i % 13 == 0) {
        canvas.drawRect(square(r, c), fill(playerPaints[i ~/ 13].color));
      }
      canvas.drawRect(square(r, c), grid);
    }
    for (var p = 0; p < LudoBoard.players; p++) {
      for (var s = LudoBoard.lastOnTrack + 1; s < LudoBoard.home; s++) {
        final (r, c) = LudoBoard.position(p, 0, s);
        final box = square(r - 0.5, c - 0.5);
        canvas
          ..drawRect(box, fill(playerPaints[p].color))
          ..drawRect(box, grid)
          ..drawCircle(box.center, cell * 0.1, fill(playerPaints[p].light));
      }
    }
    for (final i in LudoBoard.stars) {
      final (r, c) = LudoBoard.path[i];
      final own = i % 13 == 0;
      rosette(
        canvas,
        square(r, c).center,
        cell * 0.42,
        own ? _paper : const Color(0xFFC9803A),
        own ? const Color(0xFFFFE08A) : const Color(0xFFF0C98A),
        own ? playerPaints[i ~/ 13].dark : Room.maroon,
      );
    }
  }

  void _yard(Canvas canvas, double cell, int p) {
    final (r, c) = _corners[p];
    final box = Rect.fromLTWH(c * cell, r * cell, 6 * cell, 6 * cell);
    final paint = playerPaints[p];
    canvas.drawRect(box, fill(paint.color));
    for (final (x, y, turn) in const [
      (0.55, 0.55, 0.0),
      (5.45, 0.55, pi / 2),
      (5.45, 5.45, pi),
      (0.55, 5.45, -pi / 2),
    ]) {
      paisley(
        canvas,
        box.topLeft + Offset(x * cell, y * cell),
        cell * 0.36,
        paint.light,
        turn - 0.6,
      );
    }
    canvas
      ..drawRect(
        box.deflate(cell * 0.14),
        pen(_gold, cell * 0.08, cap: StrokeCap.butt),
      )
      ..drawCircle(box.center, cell * 2.35, fill(paint.dark))
      ..drawCircle(box.center, cell * 2.2, fill(_paper));
    petals(
      canvas,
      box.center,
      cell * 2.15,
      16,
      Color.lerp(paint.light, _paper, 0.35)!,
    );
    canvas.drawCircle(box.center, cell * 0.35, fill(paint.color));
    for (var t = 0; t < LudoBoard.tokens; t++) {
      final (y, x) = LudoBoard.position(p, t, LudoBoard.yard);
      final at = Offset(x * cell, y * cell);
      canvas
        ..drawCircle(at, cell * 0.62, fill(paint.dark))
        ..drawCircle(
          at,
          cell * 0.54,
          fill(Color.lerp(paint.color, Colors.white, 0.25)!),
        );
    }
  }

  void _home(Canvas canvas, double cell) {
    final middle = Offset(7.5 * cell, 7.5 * cell);
    final corners = [
      Offset(6 * cell, 9 * cell),
      Offset(6 * cell, 6 * cell),
      Offset(9 * cell, 6 * cell),
      Offset(9 * cell, 9 * cell),
    ];
    for (var p = 0; p < LudoBoard.players; p++) {
      final wedge = [corners[p], corners[(p + 1) % 4], middle];
      polygon(canvas, wedge, fill(playerPaints[p].color));
      polygon(canvas, wedge, pen(_gold, cell * 0.07));
    }
    rosette(canvas, middle, cell * 0.72, _paper, _gold, Room.maroon);
  }

  @override
  bool shouldRepaint(_LudoPainter old) => false;
}
