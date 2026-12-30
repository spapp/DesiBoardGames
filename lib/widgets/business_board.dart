import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../games/business/business_board.dart';
import '../games/business/business_engine.dart';
import 'art.dart';
import 'scene_art.dart';

/// Where things stand in the picture of the board, taken by the camera in
/// tool/scene3d/business3d.js. Results are in widths of the picture; points on
/// the board are in its own units, with (0, 0) in the middle.
abstract final class BusinessView {
  static const aspect = 1644 / 1858;

  static const _across = 132.14396 / 1644;
  static const _lean = 0.00406612;
  static const _high = 1003.86865 / 1644;
  static const _deep = 122.28806 / 1644;
  static const _top = 100 / 1644;

  static double scale(double z) => 1 / (1 - _lean * z);

  static Offset spot(Offset p) {
    final s = scale(p.dy);
    return Offset(0.5 + _across * p.dx * s, (_high + _deep * p.dy) * s - _top);
  }

  /// One unit on the board, in widths of the picture.
  static const unit = _across;

  // The board is taller than wide, as a phone is: 11.2 by 13.8.
  static const _half = 5.6;
  static const _tall = 6.9;
  static const _wide = 1.6;
  static const _long = 1.9;
  static const _step = 1.25;

  /// The free middle of the board, inside the squares.
  static const middle = Rect.fromLTRB(-4, -5, 4, 5);

  /// The part of the board a square covers.
  static Rect square(int i) {
    final side = i ~/ 9;
    final n = i % 9;
    final m = middle;
    if (n == 0) {
      return switch (side) {
            0 => Offset(-_half, m.bottom),
            1 => Offset(m.right, m.bottom),
            2 => Offset(m.right, -_tall),
            _ => const Offset(-_half, -_tall),
          } &
          const Size(_wide, _long);
    }
    final k = n - 1.0;
    return switch (side) {
      0 => Rect.fromLTWH(m.left + k, m.bottom, 1, _long),
      1 => Rect.fromLTWH(m.right, m.bottom - _step * n, _wide, _step),
      2 => Rect.fromLTWH(m.right - n, -_tall, 1, _long),
      _ => Rect.fromLTWH(-_half, m.top + _step * k, _wide, _step),
    };
  }

  /// A point of a square: [along] to its right as seen from the middle of the
  /// board, [inward] towards the middle. Both run from -0.5 to 0.5.
  static Offset within(int i, double along, double inward) {
    final r = square(i);
    final side = i % 9 == 0 ? 0 : i ~/ 9;
    final (x, y) = switch (side) {
      0 => (along, -inward),
      1 => (-inward, -along),
      2 => (-along, inward),
      _ => (inward, along),
    };
    return r.center + Offset(x * r.width, y * r.height);
  }

  /// The square under a point of the picture, or null.
  static int? hit(Offset at) {
    final y = at.dy + _top;
    final z = (y - _high) / (_deep + _lean * y);
    final x = (at.dx - 0.5) * (1 - _lean * z) / _across;
    for (var i = 0; i < businessBoard.length; i++) {
      if (square(i).contains(Offset(x, z))) return i;
    }
    return null;
  }
}

/// Pictures in the sheet: a row of things, a row of dice, a row of shadows.
abstract final class BusinessArt {
  static const house = 4;
  static const hotel = 5;
  static const coin = 6;
  static const _cell = 210 / 1644;
  static const _footX = 85 / 1644;
  static const _footY = 133.86865 / 1644;

  /// Paints one picture with its foot at [at]; [size] is the board's width.
  static void paint(
    Canvas canvas,
    ui.Image sheet,
    int column,
    int row,
    Offset at,
    double size, {
    double turn = 0,
    double opacity = 1,
  }) {
    final cell = sheet.width / 7;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(turn)
      ..drawImageRect(
        sheet,
        Rect.fromLTWH(column * cell, row * cell, cell, cell),
        Rect.fromLTWH(
          -_footX * size,
          -_footY * size,
          _cell * size,
          _cell * size,
        ),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0)),
      )
      ..restore();
  }
}

/// A player's token by itself: auto, elephant, taxi or engine.
class BusinessTokenView extends StatelessWidget {
  const BusinessTokenView({
    super.key,
    required this.player,
    required this.sheet,
  });

  final int player;
  final ui.Image? sheet;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _TokenPainter(player, sheet), size: Size.infinite);
}

class _TokenPainter extends CustomPainter {
  const _TokenPainter(this.player, this.sheet);

  final int player;
  final ui.Image? sheet;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = this.sheet;
    if (sheet == null) return;
    BusinessArt.paint(
      canvas,
      sheet,
      player,
      0,
      Offset(size.width / 2, size.height * 0.62),
      size.shortestSide * 11,
    );
  }

  @override
  bool shouldRepaint(_TokenPainter old) =>
      old.player != player || old.sheet != sheet;
}

/// The board with its dice, tokens, houses and the colours of the owners.
class BusinessBoardView extends StatefulWidget {
  const BusinessBoardView({
    super.key,
    required this.game,
    required this.shown,
    required this.active,
    required this.rolling,
    required this.die,
    required this.sheet,
    this.diceUp = 0,
    this.onSquare,
  });

  /// How far the dice lie above the middle, to leave room for buttons there.
  final double diceUp;

  final BusinessGame game;

  /// Where each token is on screen.
  final List<int> shown;

  /// Whose turn it is on screen.
  final int active;
  final bool rolling;

  /// The tumbling dice, and the sheet with everything else; null at first.
  final ui.Image? die;
  final ui.Image? sheet;
  final ValueChanged<int>? onSquare;

  @override
  State<BusinessBoardView> createState() => _BusinessBoardViewState();
}

class _BusinessBoardViewState extends State<BusinessBoardView>
    with TickerProviderStateMixin {
  late final AnimationController _throw = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  late final List<AnimationController> _hops = [
    for (var p = 0; p < BusinessGame.players; p++)
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 140),
        value: 1,
      ),
  ];

  /// New houses drop into place.
  late final AnimationController _grow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  );
  late List<int> _from = [...widget.shown];
  late List<int> _built = [...widget.game.built];
  Set<int> _fresh = const {};

  @override
  void didUpdateWidget(BusinessBoardView old) {
    super.didUpdateWidget(old);
    final still = MediaQuery.disableAnimationsOf(context);
    if (widget.rolling && !old.rolling && !still) _throw.forward(from: 0);
    for (var p = 0; p < _hops.length; p++) {
      final to = widget.shown[p];
      if (to == old.shown[p]) continue;
      _from = [..._from]..[p] = old.shown[p];
      final way = (to - old.shown[p]).abs();
      final near = way == 1 || way == businessBoard.length - 1;
      _hops[p].duration = Duration(milliseconds: near ? 140 : 600);
      if (still) {
        _hops[p].value = 1;
      } else {
        _hops[p].forward(from: 0);
      }
    }
    final built = widget.game.built;
    final fresh = {
      for (var s = 0; s < built.length; s++)
        if (built[s] > _built[s]) s,
    };
    if (fresh.isNotEmpty) {
      _fresh = fresh;
      if (!still) _grow.forward(from: 0);
    }
    _built = [...built];
  }

  @override
  void dispose() {
    _throw.dispose();
    _grow.dispose();
    for (final h in _hops) {
      h.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: BusinessView.aspect,
    child: LayoutBuilder(
      builder: (context, box) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: widget.onSquare == null
            ? null
            : (d) {
                final s = BusinessView.hit(d.localPosition / box.maxWidth);
                if (s != null) widget.onSquare!(s);
              },
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            const RepaintBoundary(
              child: Image(
                image: AssetImage(SceneFiles.businessBoard),
                fit: BoxFit.fill,
                filterQuality: FilterQuality.medium,
                gaplessPlayback: true,
                excludeFromSemantics: true,
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: _TownPainter(widget.game, widget.sheet, _fresh, _grow),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: _MovingPainter(
                  game: widget.game,
                  shown: widget.shown,
                  active: widget.active,
                  from: _from,
                  die: widget.die,
                  sheet: widget.sheet,
                  diceUp: widget.diceUp,
                  toss: _throw,
                  hops: _hops,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Who owns what, and the houses: it only changes when something is bought.
class _TownPainter extends CustomPainter {
  _TownPainter(this.game, this.sheet, this.fresh, this.grow)
    : owner = [...game.owner],
      built = [...game.built],
      pledged = [...game.pledged],
      super(repaint: grow);

  final BusinessGame game;
  final ui.Image? sheet;
  final Set<int> fresh;
  final Animation<double> grow;
  final List<int> owner;
  final List<int> built;
  final List<bool> pledged;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    Offset at(int s, double along, double inward) =>
        BusinessView.spot(BusinessView.within(s, along, inward)) * w;
    for (var s = 0; s < owner.length; s++) {
      final p = owner[s];
      if (p < 0) continue;
      final paint = playerPaints[p];
      if (pledged[s]) {
        polygon(canvas, [
          at(s, -0.5, 0.5),
          at(s, 0.5, 0.5),
          at(s, 0.5, -0.5),
          at(s, -0.5, -0.5),
        ], fill(const Color(0x8C2A2A30)));
      }
      // The owner's colour on the frame, with the owner's shape.
      polygon(canvas, [
        at(s, -0.47, -0.51),
        at(s, 0.47, -0.51),
        at(s, 0.47, -0.62),
        at(s, -0.47, -0.62),
      ], fill(pledged[s] ? const Color(0xFF6A6A70) : paint.color));
      final mark = at(s, 0, -0.575);
      final r = BusinessView.unit * w * 0.15;
      canvas
        ..drawCircle(mark, r * 1.25, fill(const Color(0xFFFFF4DC)))
        ..drawCircle(mark, r * 1.25, pen(const Color(0xFF4A2012), r * 0.16));
      playerShape(canvas, p, mark, r * 0.82, paint.color);
    }
    final sheet = this.sheet;
    if (sheet == null) return;
    final order =
        [
          for (var s = 0; s < built.length; s++)
            if (built[s] > 0) s,
        ]..sort(
          (a, b) =>
              BusinessView.square(a).center.dy
                  .compareTo(BusinessView.square(b).center.dy),
        );
    for (final s in order) {
      final hotel = built[s] == Bank.hotel;
      final n = hotel ? 1 : built[s];
      for (var i = 0; i < n; i++) {
        final p = BusinessView.within(
          s,
          (i - (n - 1) / 2) * 0.31,
          hotel ? 0.5 : 0.41,
        );
        final k = BusinessView.scale(p.dy) * w;
        final last = fresh.contains(s) && i == n - 1;
        final t = last ? grow.value : 1.0;
        final drop = (1 - Curves.bounceOut.transform(t)) * w * 0.09;
        final foot = BusinessView.spot(p) * w;
        BusinessArt.paint(canvas, sheet, hotel ? 2 : 1, 2, foot, k);
        BusinessArt.paint(
          canvas,
          sheet,
          hotel ? BusinessArt.hotel : BusinessArt.house,
          0,
          foot - Offset(0, drop),
          k * (hotel ? 1.12 : 1.15),
          opacity: min(1, t * 4),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_TownPainter old) => true;
}

class _MovingPainter extends CustomPainter {
  _MovingPainter({
    required this.game,
    required this.shown,
    required this.active,
    required this.from,
    required this.die,
    required this.sheet,
    required this.diceUp,
    required this.toss,
    required this.hops,
  }) : super(repaint: Listenable.merge([toss, ...hops]));

  final BusinessGame game;
  final List<int> shown;
  final int active;
  final List<int> from;
  final ui.Image? die;
  final ui.Image? sheet;
  final double diceUp;
  final Animation<double> toss;
  final List<AnimationController> hops;

  /// Where a token stands in its square and its size: alone it is large and
  /// below the name; those who share a square stand apart and are smaller.
  (Offset, double) _stand(int player, int square) {
    final r = BusinessView.square(square);
    final here = [
      for (var q = 0; q < shown.length; q++)
        if (game.playing(q) && shown[q] == shown[player]) q,
    ];
    final n = here.length;
    if (n < 2) return (r.center + Offset(0, r.height * 0.15), 1);
    final i = here.indexOf(player);
    final columns = r.width > 1.2 || n > 2 ? 2 : 1;
    final rows = (n / columns).ceil();
    final x = columns == 1 ? 0.0 : (i % 2 - 0.5) * r.width * 0.48;
    final y = rows == 1 ? 0.12 : (i ~/ columns - 0.5) * r.height * 0.42 + 0.14;
    return (
      r.center + Offset(x, y),
      min(0.8, 0.94 * min(r.width / columns, r.height / rows)),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = this.sheet;
    if (sheet == null) return;
    final w = size.width;
    _dice(canvas, sheet, w);

    final here = shown[active];
    if (game.phase != BusinessPhase.over) {
      // The square of the player whose turn it is.
      Offset at(double a, double b) =>
          BusinessView.spot(BusinessView.within(here, a, b)) * w;
      final path = Path()
        ..addPolygon([
          at(-0.5, 0.5),
          at(0.5, 0.5),
          at(0.5, -0.5),
          at(-0.5, -0.5),
        ], true);
      canvas
        ..drawPath(path, fill(const Color(0x40FFE27A)))
        ..drawPath(path, pen(const Color(0xFFFFE27A), w * 0.006));
    }

    final men = <(int, Offset, double, double)>[];
    for (var p = 0; p < shown.length; p++) {
      if (!game.playing(p)) continue;
      final t = hops[p].value;
      final (a, _) = _stand(p, from[p]);
      final (b, large) = _stand(p, shown[p]);
      final far = (a - b).distance > 2.4;
      final e = Curves.easeInOut.transform(t);
      men.add((
        p,
        Offset.lerp(a, b, e)!,
        t < 1 ? sin(t * pi) * (far ? 2.6 : 0.42) : 0,
        large,
      ));
    }
    men.sort((a, b) => a.$2.dy.compareTo(b.$2.dy));
    for (final (_, p, high, large) in men) {
      BusinessArt.paint(
        canvas,
        sheet,
        0,
        2,
        BusinessView.spot(p) * w + Offset(high * w * 0.018, 0),
        w * BusinessView.scale(p.dy) * large,
        opacity: 1 - min(0.6, high * 0.25),
      );
    }
    for (final (who, p, high, large) in men) {
      BusinessArt.paint(
        canvas,
        sheet,
        who,
        0,
        BusinessView.spot(p) * w - Offset(0, high * BusinessView.unit * w),
        w * BusinessView.scale(p.dy) * large * (who == active ? 1.1 : 1),
      );
    }
  }

  static const _die = 1.25;

  /// The throw is decided before it is shown; the tumbling only leads to it.
  void _dice(Canvas canvas, ui.Image sheet, double w) {
    final t = toss.value;
    final e = Curves.easeOutCubic.transform(t);
    for (final (i, face) in [game.dice.$1, game.dice.$2].indexed) {
      final rest = Offset(i == 0 ? -0.95 : 1, (i == 0 ? 0.3 : 0.75) - diceUp);
      final start = Offset(i == 0 ? -3.2 : -2.2, 4.4);
      final p = Offset.lerp(start, rest, e)!;
      final bounce = sin(t * pi * 2.6 + i * 0.3).abs() * (1 - t) * 2.1;
      final at = BusinessView.spot(p) * w;
      final up = Offset(0, bounce * BusinessView.unit * w);
      BusinessArt.paint(
        canvas,
        sheet,
        3,
        2,
        at,
        w * _die,
        opacity: 1 - min(0.7, bounce * 0.4),
      );
      final die = this.die;
      if (t < 0.86 && die != null) {
        paintSpin(
          canvas,
          die,
          (t * (i == 0 ? 1.9 : 2.3) + i * 0.3) % 1,
          at - up - Offset(0, BusinessView.unit * w * 0.3),
          BusinessView.unit * w * 1.5 * _die,
        );
      } else {
        BusinessArt.paint(canvas, sheet, face - 1, 1, at - up, w * _die);
      }
    }
  }

  @override
  bool shouldRepaint(_MovingPainter old) => true;
}

/// Coins that fly from one player to another, over the names and the board.
class CoinFlight extends StatefulWidget {
  const CoinFlight({
    super.key,
    required this.payments,
    required this.sheet,
    required this.place,
  });

  final List<Payment> payments;
  final ui.Image? sheet;

  /// Where a player's money is, or the bank's (-1), in this widget's box.
  final Offset Function(int player, Size size) place;

  @override
  State<CoinFlight> createState() => _CoinFlightState();
}

class _CoinFlightState extends State<CoinFlight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fly = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 820),
    value: 1,
  );

  @override
  void didUpdateWidget(CoinFlight old) {
    super.didUpdateWidget(old);
    if (widget.payments.isNotEmpty &&
        !identical(widget.payments, old.payments) &&
        !MediaQuery.disableAnimationsOf(context)) {
      _fly.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _fly.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      size: Size.infinite,
      painter: _CoinPainter(widget.payments, widget.sheet, widget.place, _fly),
    ),
  );
}

class _CoinPainter extends CustomPainter {
  _CoinPainter(this.payments, this.sheet, this.place, this.fly)
    : super(repaint: fly);

  final List<Payment> payments;
  final ui.Image? sheet;
  final Offset Function(int player, Size size) place;
  final Animation<double> fly;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = this.sheet;
    final t = fly.value;
    if (sheet == null || t >= 1) return;
    for (final pay in payments) {
      final a = place(pay.from, size);
      final b = place(pay.to, size);
      final n = (2 + pay.amount ~/ 500).clamp(3, 9);
      for (var i = 0; i < n; i++) {
        final k = ((t - i * 0.055) / 0.55).clamp(0.0, 1.0);
        if (k == 0 || k == 1) continue;
        final e = Curves.easeInOut.transform(k);
        final way = b - a;
        final side = Offset(way.dy, -way.dx) * (0.12 * ((i % 3) - 1));
        BusinessArt.paint(
          canvas,
          sheet,
          BusinessArt.coin,
          0,
          Offset.lerp(a, b, e)! +
              side * sin(k * pi) -
              Offset(0, sin(k * pi) * 34),
          size.width * 1.06,
          turn: sin(k * 9 + i) * 0.4,
          opacity: min(1, (1 - k) * 5),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_CoinPainter old) => true;
}
