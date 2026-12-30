import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../games/carrom/carrom_physics.dart';
import '../games/carrom/carrom_session.dart';
import 'art.dart';
import 'scene_art.dart';

/// Where things stand in the picture of the board, taken by the camera in
/// tool/scene3d/k.html. Results are in widths of the picture; points on the
/// board are in centimetres, with (0, 0) in the middle.
abstract final class CarromView {
  static const aspect = 1784 / 1738;

  static const unit = 21.313541 / 1784;
  static const _lean = 0.00038953;
  static const _high = 1002.297799 / 1784;
  static const deep = 20.599316 / 1784;
  static const _top = 144 / 1784;

  static double scale(double y) => 1 / (1 - _lean * y);

  static Offset spot(double x, double y) {
    final s = scale(y);
    return Offset(0.5 + unit * x * s, (_high + deep * y) * s - _top);
  }

  // One cell of the sheet of pieces, and where in it the piece stands.
  static const _cell = 120 / 1784;
  static const _footX = 60 / 1784;
  static const _footY = 60.297799 / 1784;
}

/// Columns of the sheet: white, black, queen, striker and two shadows.
int _column(int piece) => Piece.white(piece)
    ? 0
    : Piece.black(piece)
    ? 1
    : piece == Piece.queen
    ? 2
    : 3;

/// One piece by itself, for names and buttons.
class CarromPieceView extends StatelessWidget {
  const CarromPieceView({super.key, required this.piece, required this.sheet});

  final int piece;
  final ui.Image? sheet;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _PiecePainter(piece, sheet), size: Size.infinite);
}

class _PiecePainter extends CustomPainter {
  const _PiecePainter(this.piece, this.sheet);

  final int piece;
  final ui.Image? sheet;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = this.sheet;
    if (sheet == null) return;
    paintCarromPiece(
      canvas,
      sheet,
      piece,
      size.center(Offset.zero),
      size.shortestSide * (piece == Piece.striker ? 0.94 : 0.9),
    );
  }

  @override
  bool shouldRepaint(_PiecePainter old) =>
      old.piece != piece || old.sheet != sheet;
}

/// Paints a piece [wide] across with its middle at [at].
void paintCarromPiece(
  Canvas canvas,
  ui.Image sheet,
  int piece,
  Offset at,
  double wide, {
  double opacity = 1,
}) {
  final cell = sheet.height.toDouble();
  final real = CarromTable.radius(piece) * 2 * CarromView.unit;
  final size = wide / real * CarromView._cell;
  canvas.drawImageRect(
    sheet,
    Rect.fromLTWH(_column(piece) * cell, 0, cell, cell),
    Rect.fromCenter(center: at, width: size, height: size),
    Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(255, 255, 255, opacity),
  );
}

/// The board. Pull back anywhere on it to aim, let go to strike.
class CarromBoardView extends StatefulWidget {
  const CarromBoardView({
    super.key,
    required this.session,
    required this.aim,
    required this.sheet,
    required this.onPull,
    required this.onRelease,
    required this.onCancel,
    required this.onKnock,
  });

  final CarromSession session;
  final ValueNotifier<CarromAim> aim;
  final ui.Image? sheet;
  final void Function(double angle, double power) onPull;
  final VoidCallback onRelease;
  final VoidCallback onCancel;

  /// Something is heard: how hard, and what it was.
  final void Function(double force, {bool cushion, bool pocket}) onKnock;

  @override
  State<CarromBoardView> createState() => _CarromBoardViewState();
}

class _CarromBoardViewState extends State<CarromBoardView>
    with TickerProviderStateMixin {
  /// Runs through the pictures of a strike.
  late final AnimationController _film = AnimationController(vsync: this)
    ..addListener(_listen);

  /// The board turns to the other player when two people share the phone.
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    value: widget.session.flipped ? 1 : 0,
  );

  /// Coins that come back drop onto the board.
  late final AnimationController _back = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    value: 1,
  );
  Set<int> _returned = const {};
  int _heard = 0;
  int _fell = 0;
  int _quiet = -10;
  Offset? _start;
  double _angle = 0;

  @override
  void initState() {
    super.initState();
    _begin(widget.session.run);
  }

  void _begin(Run? run) {
    if (run == null) return;
    _heard = 0;
    _fell = 0;
    _quiet = -10;
    _film
      ..duration = run.length
      ..forward(from: 0);
  }

  double _frame(Run run) =>
      _film.value * run.length.inMilliseconds * Run.rate / 1000;

  /// Plays the sounds whose moment has come.
  void _listen() {
    final run = widget.session.run;
    if (run == null) return;
    final now = _frame(run);
    var force = 0.0;
    var cushion = false;
    while (_heard < run.knocks.length && run.knocks[_heard].frame <= now) {
      final k = run.knocks[_heard++];
      if (k.force > force) {
        force = k.force;
        cushion = k.cushion;
      }
    }
    // Many coins touch at once in a break: one sound for a moment is enough.
    if (force > 0.05 && now - _quiet > 2.5) {
      _quiet = now.round();
      widget.onKnock(force.clamp(0.12, 1.0), cushion: cushion);
    }
    while (_fell < run.drops.length && run.drops[_fell].frame <= now) {
      _fell++;
      widget.onKnock(1, pocket: true);
    }
  }

  @override
  void didUpdateWidget(CarromBoardView old) {
    super.didUpdateWidget(old);
    final s = widget.session;
    if (!identical(s.run, old.session.run)) _begin(s.run);
    if (!identical(s, old.session) && s.still) {
      final last = s.last;
      _returned = {
        if (last != null)
          for (final d in last.drops)
            if (d.piece != Piece.striker && !s.game.layout.gone[d.piece])
              d.piece,
        // A penalty coin was off the board before the strike.
        if (old.session.run != null)
          for (var i = 0; i < Piece.striker; i++)
            if (old.session.game.layout.gone[i] && !s.game.layout.gone[i]) i,
      };
      if (_returned.isNotEmpty) {
        MediaQuery.disableAnimationsOf(context)
            ? _back.value = 1
            : _back.forward(from: 0);
      }
    }
    if (s.flipped != old.session.flipped) {
      final to = s.flipped ? 1.0 : 0.0;
      MediaQuery.disableAnimationsOf(context)
          ? _turn.value = to
          : _turn.animateTo(to, curve: Curves.easeInOutCubic);
    }
  }

  @override
  void dispose() {
    _film.dispose();
    _turn.dispose();
    _back.dispose();
    super.dispose();
  }

  void _pull(Offset now, double width) {
    final start = _start;
    if (start == null) return;
    final d = now - start;
    // The striker goes the other way than the finger.
    final right = -d.dx / (CarromView.unit * width);
    final ahead = d.dy / (CarromView.deep * width);
    final far = sqrt(right * right + ahead * ahead);
    if (far < 0.4) return widget.onPull(0, 0);
    // Pulled to the front: nothing to aim at behind the player.
    if (ahead <= 0) return widget.onPull(right > 0 ? 1.48 : -1.48, 0);
    // A long pull for full power, and small steps at the soft end.
    final power = pow(((far - 1) / 27).clamp(0.0, 1.0), 1.25).toDouble();
    // Once pulled, the aim follows the finger gently, so a small shake or the
    // lifting of the finger does not throw it off.
    final wish = atan2(right, ahead);
    _angle = far < 4 ? wish : _angle + (wish - _angle) * 0.45;
    widget.onPull(_angle, power);
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: CarromView.aspect,
    child: LayoutBuilder(
      builder: (context, box) {
        final mine = widget.session.personsTurn;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: mine ? (d) => _start = d.localPosition : null,
          onPanUpdate: mine
              ? (d) => _pull(d.localPosition, box.maxWidth)
              : null,
          onPanEnd: mine
              ? (_) {
                  _start = null;
                  widget.onRelease();
                }
              : null,
          onPanCancel: mine
              ? () {
                  _start = null;
                  widget.onCancel();
                }
              : null,
          child: Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              const RepaintBoundary(
                child: Image(
                  image: AssetImage(SceneFiles.carromBoard),
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                ),
              ),
              RepaintBoundary(
                child: CustomPaint(
                  painter: _TablePainter(
                    session: widget.session,
                    aim: widget.aim,
                    sheet: widget.sheet,
                    returned: _returned,
                    film: _film,
                    turn: _turn,
                    back: _back,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _TablePainter extends CustomPainter {
  _TablePainter({
    required this.session,
    required this.aim,
    required this.sheet,
    required this.returned,
    required this.film,
    required this.turn,
    required this.back,
  }) : super(repaint: Listenable.merge([aim, film, turn, back]));

  final CarromSession session;
  final ValueNotifier<CarromAim> aim;
  final ui.Image? sheet;
  final Set<int> returned;
  final Animation<double> film;
  final Animation<double> turn;
  final Animation<double> back;

  static final _places = Float32List(Piece.count * 8);
  static final _cells = Float32List(Piece.count * 8);
  static final _colors = Int32List(Piece.count * 2);

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = this.sheet;
    if (sheet == null) return;
    final w = size.width;
    final angle = turn.value * pi;
    final c = cos(angle);
    final s = sin(angle);
    // A point of the board, turned as the board is.
    (double, double) turned(double x, double y) =>
        (x * c - y * s, x * s + y * c);
    Offset at(double x, double y) {
      final (tx, ty) = turned(x, y);
      return CarromView.spot(tx, ty) * w;
    }

    final run = session.run;
    final layout = session.game.layout;
    final side = session.game.turn;
    final line = side == 0 ? CarromTable.baseline : -CarromTable.baseline;
    final a = aim.value;
    if (run == null && !session.over) {
      _aimLine(canvas, w, at, a, layout, side, over: false);
    }

    // All pieces in one call, their shadows before them.
    final cell = sheet.height.toDouble();
    var n = 0;
    void stamp(
      int column,
      double x,
      double y, {
      double grow = 1,
      double opacity = 1,
      double lift = 0,
    }) {
      final (tx, ty) = turned(x, y);
      final k = CarromView.scale(ty) * grow * CarromView._cell * w / cell;
      final foot = CarromView.spot(tx, ty) * w;
      final i = n * 4;
      _places[i] = k;
      _places[i + 1] = 0;
      _places[i + 2] =
          foot.dx - CarromView._footX / CarromView._cell * cell * k;
      _places[i + 3] =
          foot.dy -
          CarromView._footY / CarromView._cell * cell * k -
          lift * CarromView.unit * w;
      _cells[i] = column * cell;
      _cells[i + 1] = 0;
      _cells[i + 2] = (column + 1) * cell;
      _cells[i + 3] = cell;
      _colors[n] = Color.fromRGBO(
        255,
        255,
        255,
        opacity.clamp(0.0, 1.0),
      ).toARGB32();
      n++;
    }

    void flush() {
      if (n == 0) return;
      canvas.drawRawAtlas(
        sheet,
        Float32List.sublistView(_places, 0, n * 4),
        Float32List.sublistView(_cells, 0, n * 4),
        Int32List.sublistView(_colors, 0, n),
        BlendMode.modulate,
        null,
        Paint()..filterQuality = FilterQuality.medium,
      );
      n = 0;
    }

    if (run != null) {
      final now = film.value * run.length.inMilliseconds * Run.rate / 1000;
      final last = run.frames.length - 1;
      final f = min(now.floor(), last);
      final g = min(f + 1, last);
      final t = (now - f).clamp(0.0, 1.0);
      final from = run.frames[f];
      final to = run.frames[g];
      final fallen = {for (final d in run.drops) d.piece: d};
      for (final shadow in [true, false]) {
        for (var i = 0; i < Piece.count; i++) {
          if (i != Piece.striker && layout.gone[i]) continue;
          var x = from[i * 2] + (to[i * 2] - from[i * 2]) * t;
          var y = from[i * 2 + 1] + (to[i * 2 + 1] - from[i * 2 + 1]) * t;
          var grow = 1.0;
          var opacity = 1.0;
          final drop = fallen[i];
          if (drop != null && now >= drop.frame) {
            // Over the hole: it slips in, gets smaller and is gone.
            final k = (now - drop.frame) / 13;
            if (k >= 1 || shadow) continue;
            final (px, py) = pocketAt(drop.pocket);
            final e = Curves.easeOut.transform(k);
            x += (px - x) * e;
            y += (py - y) * e;
            grow = 1 - 0.34 * k;
            opacity = 1 - k * k * k;
          }
          stamp(
            shadow ? (i == Piece.striker ? 5 : 4) : _column(i),
            x,
            y,
            grow: grow,
            opacity: opacity,
          );
        }
        flush();
      }
      return;
    }

    final t = back.value;
    final fallenIn = Curves.bounceOut.transform(t);
    for (final shadow in [true, false]) {
      for (var i = 0; i < Piece.striker; i++) {
        if (layout.gone[i]) continue;
        final comes = returned.contains(i) && t < 1;
        stamp(
          shadow ? 4 : _column(i),
          layout.x[i],
          layout.y[i],
          grow: comes ? 1.35 - 0.35 * fallenIn : 1,
          opacity: comes ? min(1, t * 4) : 1,
          lift: comes && !shadow ? (1 - fallenIn) * 9 : 0,
        );
      }
      if (!session.over) stamp(shadow ? 5 : 3, a.x, line);
      flush();
    }
    if (!session.over) _aimLine(canvas, w, at, a, layout, side, over: true);
  }

  void _aimLine(
    Canvas canvas,
    double w,
    Offset Function(double x, double y) at,
    CarromAim a,
    Layout layout,
    int side, {

    /// The way ahead lies over the coins, the power ring under the striker.
    required bool over,
  }) {
    final unit = CarromView.unit * w;
    final line = side == 0 ? CarromTable.baseline : -CarromTable.baseline;
    final here = at(a.x, line);
    final power = a.power;
    if (power == null) {
      if (over) return;
      // A quiet ring says: this is yours to move.
      if (session.personsTurn) {
        canvas.drawCircle(
          here,
          unit * 3.1,
          pen(const Color(0xB3FFF4DC), unit * 0.34),
        );
      }
      return;
    }
    final shot = Shot(side: side, x: a.x, angle: a.angle, power: power);
    // Green, then yellow, then red.
    const soft = Color(0xFF1FA463);
    const firm = Color(0xFFFFC21A);
    const hard = Color(0xFFE5261A);
    final color = power < 0.5
        ? Color.lerp(soft, firm, power * 2)!
        : Color.lerp(firm, hard, power * 2 - 1)!;
    if (!over) {
      // How hard: a ring that fills, and a band behind the striker.
      final tail = at(
        a.x - shot.dx * (3 + power * 12),
        line - shot.dy * (3 + power * 12),
      );
      canvas
        ..drawLine(here, tail, pen(color.withValues(alpha: 0.75), unit * 1.5))
        ..drawCircle(here, unit * 3.3, pen(const Color(0x66200A02), unit * 0.8))
        ..drawArc(
          Rect.fromCircle(center: here, radius: unit * 3.3),
          -pi / 2,
          power * 2 * pi,
          false,
          pen(color, unit * 0.8),
        );
      return;
    }
    if (power < CarromController.least) return;

    final way = aimOf(layout, shot);
    final dot = fill(const Color(0xFFFFFDF4));
    final under = fill(const Color(0x66200A02));
    var first = true;
    for (var i = 1; i < way.path.length; i++) {
      final (x0, y0) = way.path[i - 1];
      final (x1, y1) = way.path[i];
      final long = sqrt(pow(x1 - x0, 2) + pow(y1 - y0, 2));
      for (var d = first ? 3.8 : 1.0; d < long - 1.6; d += 1.9) {
        final p = at(x0 + (x1 - x0) * d / long, y0 + (y1 - y0) * d / long);
        canvas
          ..drawCircle(p + Offset(0, unit * 0.12), unit * 0.42, under)
          ..drawCircle(p, unit * (first ? 0.38 : 0.28), dot);
      }
      first = false;
    }
    final (ex, ey) = way.path.last;
    final end = at(ex, ey);
    canvas.drawCircle(
      end,
      unit * CarromTable.striker,
      pen(const Color(0xE6FFFDF4), unit * 0.3),
    );
    if (way.coin < 0) return;
    // Where the coin that is met will go.
    final cx = layout.x[way.coin];
    final cy = layout.y[way.coin];
    final from = at(cx + way.goX * 1.9, cy + way.goY * 1.9);
    final to = at(cx + way.goX * 9, cy + way.goY * 9);
    canvas
      ..drawLine(from, to, pen(const Color(0x80200A02), unit * 0.75))
      ..drawLine(from, to, pen(const Color(0xFFFFE27A), unit * 0.45))
      ..drawCircle(to, unit * 0.55, fill(const Color(0xFFFFE27A)));
  }

  @override
  bool shouldRepaint(_TablePainter old) =>
      !identical(old.session, session) ||
      old.sheet != sheet ||
      old.returned != returned;
}

/// The groove under the board: slide the striker along its line here.
class StrikerSlider extends StatefulWidget {
  const StrikerSlider({
    super.key,
    required this.aim,
    required this.sheet,
    required this.flipped,
    required this.onSlide,
    required this.label,
  });

  final ValueNotifier<CarromAim> aim;
  final ui.Image? sheet;
  final bool flipped;

  /// Null when it is not the player's turn.
  final ValueChanged<double>? onSlide;
  final String label;

  static const _edge = 26.0;

  @override
  State<StrikerSlider> createState() => _StrikerSliderState();
}

class _StrikerSliderState extends State<StrikerSlider> {
  /// Where the finger wants the striker. Kept apart from where it fits, so
  /// that it can pass a coin that lies on the line.
  double _wish = 0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final StrikerSlider(:aim, :sheet, :flipped, :label, onSlide: slide) =
          widget;
      final half = box.maxWidth / 2 - StrikerSlider._edge;
      void move(Offset at) {
        final x = (at.dx - box.maxWidth / 2) / half * CarromTable.baseEnd;
        slide?.call(flipped ? -x : x);
      }

      void step(double by) => slide?.call(aim.value.x + (flipped ? -by : by));

      return Semantics(
        slider: true,
        label: label,
        onIncrease: slide == null ? null : () => step(2),
        onDecrease: slide == null ? null : () => step(-2),
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: slide == null ? null : (d) => move(d.localPosition),
          // A drag moves the striker from where it is; it never jumps.
          onHorizontalDragStart: slide == null
              ? null
              : (_) => _wish = aim.value.x,
          onHorizontalDragUpdate: slide == null
              ? null
              : (d) {
                  final by = d.delta.dx / half * CarromTable.baseEnd;
                  _wish = (_wish + (flipped ? -by : by)).clamp(
                    -CarromTable.baseEnd,
                    CarromTable.baseEnd,
                  );
                  slide(_wish);
                },
          child: SizedBox(
            height: 56,
            width: double.infinity,
            child: CustomPaint(
              painter: _GroovePainter(aim, sheet, flipped, slide != null),
            ),
          ),
        ),
      );
    },
  );
}

class _GroovePainter extends CustomPainter {
  _GroovePainter(this.aim, this.sheet, this.flipped, this.on)
    : super(repaint: aim);

  final ValueNotifier<CarromAim> aim;
  final ui.Image? sheet;
  final bool flipped;
  final bool on;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final groove = RRect.fromRectAndRadius(
      Rect.fromLTRB(4, y - 13, size.width - 4, y + 13),
      const Radius.circular(13),
    );
    canvas
      ..drawRRect(groove, fill(const Color(0xFF2A0A06)))
      ..drawRRect(groove, pen(on ? Room.brass : const Color(0x66F2C75C), 2));
    for (var i = -4; i <= 4; i++) {
      canvas.drawCircle(
        Offset(size.width / 2 + i * (size.width / 2 - 26) / 4, y),
        i == 0 ? 3 : 2,
        fill(const Color(0x80F2C75C)),
      );
    }
    final sheet = this.sheet;
    if (sheet == null) return;
    final x = aim.value.x / CarromTable.baseEnd * (flipped ? -1 : 1);
    paintCarromPiece(
      canvas,
      sheet,
      Piece.striker,
      Offset(size.width / 2 + x * (size.width / 2 - 26), y),
      46,
      opacity: on ? 1 : 0.45,
    );
  }

  @override
  bool shouldRepaint(_GroovePainter old) =>
      old.sheet != sheet || old.flipped != flipped || old.on != on;
}
