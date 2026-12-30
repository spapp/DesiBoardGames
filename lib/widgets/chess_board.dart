import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../games/chess/chess_engine.dart';
import 'art.dart';
import 'scene_art.dart';

/// Where things stand in the board picture. The picture was taken by a camera
/// that looks down at the board, so rows further away are smaller; these
/// numbers are that camera's (see tool/scene3d/chess3d.js). Everything is in
/// widths of the picture, and squares are one unit wide.
abstract final class ChessView {
  static const aspect = 1764 / 1642;

  static const _across = 198.2161 / 1764;
  static const _lean = 0.0068095;
  static const _high = 1012.9576 / 1764;
  static const _deep = 180.51946 / 1764;
  static const _top = 226 / 1764;

  /// How large a unit is in that row, against the middle of the board.
  static double scale(double row) => 1 / (1 - _lean * (row - 3.5));

  /// The middle of a square, or any point between. Row 0 is the far one.
  static Offset spot(double column, double row) {
    final s = scale(row);
    return Offset(
      0.5 + _across * (column - 3.5) * s,
      (_high + _deep * (row - 3.5)) * s - _top,
    );
  }

  /// The square under a point, as (column, row), or null beside the board.
  /// Row -1 is behind the far row, where its tall pieces reach.
  static (int, int)? square(Offset at) {
    final y = at.dy + _top;
    final z = (y - _high) / (_deep + _lean * y);
    final x = (at.dx - 0.5) * (1 - _lean * z) / _across;
    final column = (x + 4).floor();
    final row = (z + 4).floor();
    return column < 0 || column > 7 || row < -1 || row > 7
        ? null
        : (column, row);
  }

  // One cell of the sheet of pieces, and where in it the piece stands.
  static const _cellWide = 268 / 1764;
  static const _cellHigh = 288 / 1764;
  static const _footX = 88 / 1764;
  static const _footY = 200.958 / 1764;

  /// How tall a piece looks, for taps that land on its head.
  static const tall = [0.0, 0.26, 0.36, 0.4, 0.34, 0.45, 0.5];
}

/// Paints one piece from the sheet, its foot at [at]. [size] is the width of
/// the whole board.
void paintChessMan(
  Canvas canvas,
  ui.Image sheet,
  int man,
  Offset at,
  double size, {
  bool shadow = false,
  double opacity = 1,
  double turn = 0,
}) {
  final cell = Size(sheet.width / 6, sheet.height / 3);
  final row = shadow ? 2 : (man > 0 ? 0 : 1);
  final paint = Paint()
    ..filterQuality = FilterQuality.medium
    ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0));
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(turn)
    ..drawImageRect(
      sheet,
      Rect.fromLTWH(
        (man.abs() - 1) * cell.width,
        row * cell.height,
        cell.width,
        cell.height,
      ),
      Rect.fromLTWH(
        -ChessView._footX * size,
        -ChessView._footY * size,
        ChessView._cellWide * size,
        ChessView._cellHigh * size,
      ),
      paint,
    )
    ..restore();
}

/// Collects pieces and paints them in one go. A whole board is then two calls
/// to the graphics chip a frame, not one for every piece and every shadow.
class _Batch {
  _Batch(this.sheet, int most)
    : _places = Float32List(most * 4),
      _cells = Float32List(most * 4),
      _colors = Int32List(most);

  final ui.Image sheet;
  final Float32List _places;
  final Float32List _cells;
  final Int32List _colors;
  int _count = 0;

  /// The same picture as [paintChessMan] makes.
  void add(
    int man,
    Offset at,
    double size, {
    bool shadow = false,
    double opacity = 1,
    double turn = 0,
  }) {
    final wide = sheet.width / 6;
    final high = sheet.height / 3;
    final scale = ChessView._cellWide * size / wide;
    final footX = ChessView._footX / ChessView._cellWide * wide;
    final footY = ChessView._footY / ChessView._cellHigh * high;
    final c = cos(turn) * scale;
    final s = sin(turn) * scale;
    final i = _count * 4;
    _places[i] = c;
    _places[i + 1] = s;
    _places[i + 2] = at.dx - c * footX + s * footY;
    _places[i + 3] = at.dy - s * footX - c * footY;
    final left = (man.abs() - 1) * wide;
    final top = (shadow ? 2 : (man > 0 ? 0 : 1)) * high;
    _cells[i] = left;
    _cells[i + 1] = top;
    _cells[i + 2] = left + wide;
    _cells[i + 3] = top + high;
    _colors[_count] = Color.fromRGBO(
      255,
      255,
      255,
      opacity.clamp(0.0, 1.0),
    ).toARGB32();
    _count++;
  }

  void paint(Canvas canvas) {
    if (_count == 0) return;
    canvas.drawRawAtlas(
      sheet,
      Float32List.sublistView(_places, 0, _count * 4),
      Float32List.sublistView(_cells, 0, _count * 4),
      Int32List.sublistView(_colors, 0, _count),
      BlendMode.modulate,
      null,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }
}

/// A piece by itself, for buttons and lists of captured pieces.
class ChessManView extends StatelessWidget {
  const ChessManView({super.key, required this.man, required this.sheet});

  final int man;
  final ui.Image? sheet;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _ManPainter(man, sheet), size: Size.infinite);
}

class _ManPainter extends CustomPainter {
  const _ManPainter(this.man, this.sheet);

  final int man;
  final ui.Image? sheet;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = this.sheet;
    if (sheet == null) return;
    // The tallest piece fills the height; the others keep their sizes.
    paintChessMan(
      canvas,
      sheet,
      man,
      Offset(size.width / 2, size.height * 0.68),
      size.height * 5.9,
    );
  }

  @override
  bool shouldRepaint(_ManPainter old) => old.man != man || old.sheet != sheet;
}

/// One piece on its way from square to square.
class _Walk {
  const _Walk(this.man, this.from, this.to, {this.becomes});

  final int man;
  final int from;
  final int to;

  /// What a pawn is when it arrives, if not itself.
  final int? becomes;
}

/// The 3D-looking chess board. Moves glide, knights hop, and a captured piece
/// is knocked away.
class ChessBoardView extends StatefulWidget {
  const ChessBoardView({
    super.key,
    required this.game,
    required this.sheet,
    this.flipped = false,
    this.selected,
    this.targets = const {},
    this.onSquare,
  });

  final ChessGame game;

  /// All pieces in one picture; null while it loads.
  final ui.Image? sheet;

  /// Black at the bottom.
  final bool flipped;
  final int? selected;
  final Set<int> targets;
  final ValueChanged<int>? onSquare;

  @override
  State<ChessBoardView> createState() => _ChessBoardViewState();
}

class _ChessBoardViewState extends State<ChessBoardView>
    with TickerProviderStateMixin {
  late final AnimationController _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );

  /// Lifts the chosen piece and lets its marks appear.
  late final AnimationController _pick = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 190),
    value: widget.selected == null ? 0 : 1,
  );

  /// The king falls when it is mated.
  late final AnimationController _fall = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: _mated ? 1 : 0,
  );

  /// Nothing, or the board filling with pieces when a match begins.
  late final AnimationController _deal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  List<_Walk> _walks = const [];
  int _taken = 0;
  int _takenAt = 0;
  bool _back = false;

  bool get _mated => switch (widget.game.result) {
    ChessResult.whiteWins || ChessResult.blackWins => true,
    _ => false,
  };

  bool _begun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (widget.game.moves.isEmpty) _dealOut();
  }

  void _dealOut() {
    if (!MediaQuery.disableAnimationsOf(context)) _deal.forward(from: 0);
  }

  @override
  void didUpdateWidget(ChessBoardView old) {
    super.didUpdateWidget(old);
    final still = MediaQuery.disableAnimationsOf(context);
    if (!identical(widget.game, old.game)) {
      _follow(old.game, widget.game);
      if (still || _walks.isEmpty) {
        _move.value = 1;
      } else {
        _move.forward(from: 0);
      }
      if (_mated) {
        _fall.value = still ? 1 : 0;
        if (!still) _fall.forward();
      } else {
        _fall.value = 0;
      }
    }
    if (widget.selected != old.selected) {
      final chosen = widget.selected != null;
      _pick.value = chosen && still ? 1 : 0;
      if (chosen && !still) _pick.forward();
    }
  }

  /// Works out what has to move between two positions of a match.
  void _follow(ChessGame before, ChessGame after) {
    _walks = const [];
    _taken = 0;
    final was = before.moves.length;
    final now = after.moves.length;
    if (now == was + 1) {
      final m = after.moves.last;
      final old = before.board.squares;
      _back = false;
      _takenAt = m.to;
      _taken = old[m.to];
      if (old[m.from].abs() == Man.pawn &&
          _taken == 0 &&
          (m.from & 7) != (m.to & 7)) {
        _takenAt = m.to + (before.whiteToMove ? -8 : 8);
        _taken = old[_takenAt];
      }
      _walks = _walksOf(m, before.board, after.board);
    } else if (now < was && was - now <= 2) {
      // Taken back: the same moves the other way.
      _back = true;
      _walks = [
        for (var i = was; i > now; i--)
          for (final w in _walksOf(
            before.moves[i - 1],
            before.undo(was - i + 1).board,
            null,
          ))
            _Walk(w.man, w.to, w.from),
      ];
    } else if (now == 0) {
      _dealOut();
    }
  }

  List<_Walk> _walksOf(ChessMove m, ChessBoard before, ChessBoard? after) {
    final man = before.squares[m.from];
    final castled = man.abs() == Man.king && (m.to - m.from).abs() == 2;
    final right = m.to > m.from;
    return [
      _Walk(
        man,
        m.from,
        m.to,
        becomes: m.promotion == 0 ? null : after?.squares[m.to],
      ),
      if (castled)
        _Walk(
          man.sign * Man.rook,
          right ? m.to + 1 : m.to - 2,
          (m.from + m.to) ~/ 2,
        ),
    ];
  }

  @override
  void dispose() {
    _move.dispose();
    _pick.dispose();
    _fall.dispose();
    _deal.dispose();
    super.dispose();
  }

  void _tap(Offset at, double size) {
    final on = ChessView.square(at / size);
    if (on == null) return;
    final (column, row) = on;
    int squareAt(int c, int r) =>
        widget.flipped ? squareOf(7 - c, r) : squareOf(c, 7 - r);
    var square = row < 0 ? -1 : squareAt(column, row);
    final board = widget.game.board;
    bool useful(int s) {
      if (s < 0) return false;
      final man = board.squares[s];
      return widget.targets.contains(s) || (man != 0 && man > 0 == board.white);
    }

    // A tap on the head of a piece falls on the square behind it.
    if (!useful(square) && row < 7) {
      final nearer = squareAt(column, row + 1);
      final man = board.squares[nearer];
      final foot = ChessView.spot(column.toDouble(), row + 1.0);
      final up = (foot.dy - at.dy / size) / ChessView._across;
      if (man != 0 && useful(nearer) && up < ChessView.tall[man.abs()] + 0.1) {
        square = nearer;
      }
    }
    if (square >= 0) widget.onSquare?.call(square);
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: ChessView.aspect,
    child: LayoutBuilder(
      builder: (context, box) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: widget.onSquare == null
            ? null
            : (d) => _tap(d.localPosition, box.maxWidth),
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            const RepaintBoundary(
              child: Image(
                image: AssetImage(SceneFiles.chessBoard),
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                gaplessPlayback: true,
                excludeFromSemantics: true,
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: _LettersPainter(
                  widget.flipped,
                  Theme.of(context).textTheme.bodyMedium?.fontFamily,
                ),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: _MenPainter(
                  game: widget.game,
                  sheet: widget.sheet,
                  flipped: widget.flipped,
                  selected: widget.selected,
                  targets: widget.targets,
                  walks: _walks,
                  taken: _taken,
                  takenAt: _takenAt,
                  back: _back,
                  mated: _mated,
                  move: _move,
                  pick: _pick,
                  fall: _fall,
                  deal: _deal,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The letters and numbers, small in the corners of the edge squares: the
/// frame is thin so that the squares can be large.
class _LettersPainter extends CustomPainter {
  const _LettersPainter(this.flipped, this.font);

  final bool flipped;
  final String? font;

  @override
  void paint(Canvas canvas, Size size) {
    void put(String text, int column, int row, double dx, double dy) {
      final light = (column + row).isEven;
      final words = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: light ? const Color(0xFF9A4A1E) : const Color(0xFFFBE9C6),
            fontFamily: font,
            fontSize: size.width * 0.025,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      words
        ..paint(
          canvas,
          ChessView.spot(column + dx, row + dy) * size.width -
              Offset(words.width / 2, words.height / 2),
        )
        ..dispose();
    }

    for (var i = 0; i < 8; i++) {
      final n = flipped ? 7 - i : i;
      put('abcdefgh'[n], i, 7, 0.39, 0.36);
      put('${8 - n}', 0, i, -0.4, -0.35);
    }
  }

  @override
  bool shouldRepaint(_LettersPainter old) =>
      old.flipped != flipped || old.font != font;
}

class _MenPainter extends CustomPainter {
  _MenPainter({
    required this.game,
    required this.sheet,
    required this.flipped,
    required this.selected,
    required this.targets,
    required this.walks,
    required this.taken,
    required this.takenAt,
    required this.back,
    required this.mated,
    required this.move,
    required this.pick,
    required this.fall,
    required this.deal,
  }) : super(repaint: Listenable.merge([move, pick, fall, deal]));

  final ChessGame game;
  final ui.Image? sheet;
  final bool flipped;
  final int? selected;
  final Set<int> targets;
  final List<_Walk> walks;
  final int taken;
  final int takenAt;
  final bool back;
  final bool mated;
  final Animation<double> move;
  final Animation<double> pick;
  final Animation<double> fall;
  final Animation<double> deal;

  (double, double) _place(int square) {
    final file = square & 7;
    final rank = square >> 3;
    return flipped
        ? (7.0 - file, rank.toDouble())
        : (file.toDouble(), 7.0 - rank);
  }

  void _tile(Canvas canvas, double w, int square, Color color) {
    final (c, r) = _place(square);
    polygon(canvas, [
      ChessView.spot(c - 0.5, r - 0.5) * w,
      ChessView.spot(c + 0.5, r - 0.5) * w,
      ChessView.spot(c + 0.5, r + 0.5) * w,
      ChessView.spot(c - 0.5, r + 0.5) * w,
    ], fill(color));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final unit = ChessView._across * w;
    final squares = game.board.squares;
    final t = move.value;

    if (game.moves.isNotEmpty) {
      _tile(canvas, w, game.moves.last.from, const Color(0x59F7C531));
      _tile(canvas, w, game.moves.last.to, const Color(0x80F7C531));
    }
    if (game.check) {
      final king = game.board.kingSquare(white: game.whiteToMove);
      final (c, r) = _place(king);
      final at = ChessView.spot(c, r) * w;
      final glow = t < 0.7 ? 0.0 : (t - 0.7) / 0.3;
      canvas.drawOval(
        ovalRect(at, unit * 0.86, unit * 0.8),
        Paint()
          ..shader = ui.Gradient.radial(at, unit * 0.86, [
            const Color(0xFFFF2A12).withValues(alpha: 0.95 * glow),
            const Color(0x00FF2A12),
          ]),
      );
    }
    final chosen = selected;
    if (chosen != null) {
      _tile(canvas, w, chosen, const Color(0x9935C98A));
      final grown = Curves.easeOutBack.transform(pick.value);
      for (final s in targets) {
        final (c, r) = _place(s);
        final at = ChessView.spot(c, r) * w;
        final k = ChessView.scale(r) * unit * grown;
        final pawnTakes =
            squares[chosen].abs() == Man.pawn && (s & 7) != (chosen & 7);
        if (squares[s] != 0 || pawnTakes) {
          canvas.drawOval(
            ovalRect(at, k * 0.43, k * 0.4),
            pen(const Color(0xFFF0452C), k * 0.1),
          );
        } else {
          canvas
            ..drawOval(
              ovalRect(at + Offset(0, k * 0.03), k * 0.19, k * 0.175),
              fill(const Color(0x59200A02)),
            )
            ..drawOval(
              ovalRect(at, k * 0.17, k * 0.158),
              fill(const Color(0xFF24B47E)),
            );
        }
      }
    }

    final sheet = this.sheet;
    if (sheet == null) return;
    // From the far row to the near one, so nearer pieces cover others.
    final men = <_Man>[];
    final walking = t < 1 ? walks : const <_Walk>[];
    for (var s = 0; s < 64; s++) {
      final man = squares[s];
      if (man == 0 || walking.any((m) => m.to == s)) continue;
      final (c, r) = _place(s);
      var high = 0.0;
      var turn = 0.0;
      var opacity = 1.0;
      if (s == chosen) high = 0.2 * Curves.easeOut.transform(pick.value);
      if (mated && man == (game.board.white ? Man.king : -Man.king)) {
        // It rocks, then tips over.
        final f = fall.value;
        turn = f < 0.35
            ? sin(f / 0.35 * pi * 2) * 0.09
            : Curves.bounceOut.transform((f - 0.35) / 0.65) * 1.35;
      }
      final d = deal.value;
      if (d < 1) {
        // Row by row, dropped in from above.
        final mine = ((d * 1.9 - (c + (r > 3 ? 7 - r : r) * 2) * 0.08) / 0.75)
            .clamp(0.0, 1.0);
        if (mine == 0) continue;
        high = (1 - Curves.bounceOut.transform(mine)) * 2.2;
        opacity = min(1, mine * 5);
      }
      men.add(_Man(man, c, r, high: high, turn: turn, opacity: opacity));
    }
    for (final m in walking) {
      final (c0, r0) = _place(m.from);
      final (c1, r1) = _place(m.to);
      final knight = m.man.abs() == Man.knight;
      final e = knight
          ? Curves.easeInOut.transform(t)
          : Curves.easeInOutCubic.transform(t);
      final lifted = sin(t * pi) * (knight ? 1.0 : (taken != 0 ? 0.55 : 0.28));
      final becomes = m.becomes;
      final after = becomes != null && t > 0.72;
      men.add(
        _Man(
          after ? becomes : m.man,
          c0 + (c1 - c0) * e,
          r0 + (r1 - r0) * e,
          high: lifted,
          grow: after ? 1 + sin((t - 0.72) / 0.28 * pi) * 0.25 : 1,
          // It leans into the way it goes.
          turn: sin(t * pi) * (c1 - c0).sign * 0.09,
        ),
      );
    }
    if (taken != 0 && !back && t < 1) {
      final (c, r) = _place(takenAt);
      // It waits for the blow, then is thrown off.
      final hit = ((t - 0.5) / 0.5).clamp(0.0, 1.0);
      final away = walks.isEmpty ? 1.0 : (c - _place(walks.first.from).$1).sign;
      final way = away == 0 ? 1.0 : away;
      men.add(
        _Man(
          taken,
          c + way * hit * 0.95,
          r,
          high: sin(hit * pi * 0.8) * 0.7,
          turn: way * hit * 1.9,
          opacity: 1 - hit * hit,
        ),
      );
    }
    men.sort((a, b) => a.row.compareTo(b.row));
    final shadows = _Batch(sheet, men.length);
    for (final m in men) {
      if (m.turn.abs() > 0.5) continue;
      final k = ChessView.scale(m.row);
      shadows.add(
        m.man,
        ChessView.spot(m.column, m.row) * w +
            Offset(m.high * unit * 0.45, -m.high * unit * 0.16),
        w * k,
        shadow: true,
        opacity: m.opacity * (1 - min(0.6, m.high * 0.4)),
      );
    }
    shadows.paint(canvas);
    final pieces = _Batch(sheet, men.length);
    for (final m in men) {
      final k = ChessView.scale(m.row) * m.grow;
      pieces.add(
        m.man,
        ChessView.spot(m.column, m.row) * w - Offset(0, m.high * unit * 0.86),
        w * k,
        opacity: m.opacity,
        turn: m.turn,
      );
    }
    pieces.paint(canvas);
    // A puff of light where a piece was taken.
    if (taken != 0 && !back && t > 0.5 && t < 1) {
      final (c, r) = _place(takenAt);
      final at = ChessView.spot(c, r) * w;
      final f = (t - 0.5) * 2;
      for (var i = 0; i < 9; i++) {
        final a = i * 2 * pi / 9 + 0.3;
        canvas.drawCircle(
          at + Offset(cos(a), sin(a) * 0.7) * unit * (0.2 + f * 0.75),
          unit * 0.085 * (1 - f),
          fill(i.isEven ? const Color(0xFFFFC454) : const Color(0xFFFF8A3C)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MenPainter old) =>
      !identical(old.game, game) ||
      old.sheet != sheet ||
      old.flipped != flipped ||
      old.selected != selected;
}

class _Man {
  const _Man(
    this.man,
    this.column,
    this.row, {
    this.high = 0,
    this.turn = 0,
    this.opacity = 1,
    this.grow = 1,
  });

  final int man;
  final double column;
  final double row;
  final double high;
  final double turn;
  final double opacity;
  final double grow;
}
