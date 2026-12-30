import 'dart:math';

import 'package:flutter/material.dart';

import '../games/race/race.dart';
import '../l10n/l10n.dart';
import 'art.dart';
import 'baked.dart';
import 'pieces.dart';

/// A square board with the tokens of a race game on it. Everything is
/// measured in squares, [cells] of them across the whole picture.
class RaceBoard extends StatefulWidget {
  const RaceBoard({
    super.key,
    required this.cells,
    required this.painter,
    required this.position,
    required this.seats,
    required this.tokens,
    this.inset = 0,
    this.overlay,
    this.turn,
    this.movable = const {},
    this.onToken,
    this.tokenScale = 1.4,
    this.walking = false,
    this.ride,
  });

  final double cells;

  /// Width of the frame round the squares.
  final double inset;
  final CustomPainter painter;

  /// Drawn between the board and the tokens.
  final Widget? overlay;

  /// Centre of a token as (row, column), from player, token and progress.
  final (double, double) Function(int, int, int) position;
  final List<Seat> seats;
  final List<List<int>> tokens;
  final int? turn;
  final Set<int> movable;
  final ValueChanged<int>? onToken;
  final double tokenScale;

  /// A token is stepping along, square by square.
  final bool walking;

  /// A path to follow instead of a hop, such as a snake.
  final (double, double) Function(double)? Function(int from, int to)? ride;

  @override
  State<RaceBoard> createState() => _RaceBoardState();
}

class _Spot {
  const _Spot(this.player, this.token, this.at, this.size, {this.live = false});

  final int player;
  final int token;

  /// Where the token stands, and how wide it is drawn.
  final Offset at;
  final double size;
  final bool live;
}

class _RaceBoardState extends State<RaceBoard> {
  // Petals that fly up where a token was captured.
  final List<(Object, int, (double, double))> _bursts = [];

  @override
  void didUpdateWidget(RaceBoard old) {
    super.didUpdateWidget(old);
    if (!old.walking || widget.walking || widget.ride != null) return;
    for (var p = 0; p < widget.tokens.length; p++) {
      for (var t = 0; t < widget.tokens[p].length; t++) {
        final before = old.tokens[p][t];
        if (widget.tokens[p][t] < before) {
          _bursts.add((Object(), p, widget.position(p, t, before)));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, box) {
          final cell = box.maxWidth / widget.cells;
          final spots = _spots(cell);
          final onToken = widget.onToken;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: onToken == null || widget.movable.isEmpty
                ? null
                : (tap) => _pick(tap.localPosition, spots),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(box.maxWidth * 0.04),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0x73000000),
                          offset: Offset(0, box.maxWidth * 0.018),
                          blurRadius: box.maxWidth * 0.03,
                        ),
                      ],
                    ),
                    child: Baked(painter: widget.painter),
                  ),
                ),
                if (widget.overlay != null)
                  Positioned.fill(child: IgnorePointer(child: widget.overlay)),
                for (final spot in spots) _token(context, spot, cell),
                for (final (key, player, at) in _bursts)
                  _burst(key, player, _place(at, cell), cell),
              ],
            ),
          );
        },
      ),
    );
  }

  Offset _place((double, double) at, double cell) =>
      Offset(at.$2 + widget.inset, at.$1 + widget.inset) * cell;

  /// The nearest token that can move, within a comfortable finger's reach.
  void _pick(Offset tap, List<_Spot> spots) {
    _Spot? best;
    var reach = 40.0;
    for (final spot in spots) {
      if (!spot.live) continue;
      final away = (spot.at - Offset(0, spot.size * 0.2) - tap).distance;
      if (away < reach) {
        reach = away;
        best = spot;
      }
    }
    if (best != null) widget.onToken?.call(best.token);
  }

  List<_Spot> _spots(double cell) {
    // Tokens sharing a square stand side by side.
    final groups = <(double, double), List<(int, int)>>{};
    for (var p = 0; p < widget.tokens.length; p++) {
      if (widget.seats[p] == Seat.off) continue;
      for (var t = 0; t < widget.tokens[p].length; t++) {
        final at = widget.position(p, t, widget.tokens[p][t]);
        groups.putIfAbsent(at, () => []).add((p, t));
      }
    }
    final spots = <_Spot>[];
    groups.forEach((at, group) {
      final n = group.length;
      final columns = n <= 1 ? 1 : (n <= 4 ? 2 : 3);
      final rows = (n / columns).ceil();
      final scale = n == 1 ? 1.0 : (columns == 2 ? 0.76 : 0.58);
      for (final (i, (p, t)) in group.indexed) {
        final shift = Offset(
          (i % columns - (columns - 1) / 2) * 0.5,
          (i ~/ columns - (rows - 1) / 2) * 0.44,
        );
        spots.add(
          _Spot(
            p,
            t,
            _place(at, cell) + shift * cell,
            cell * widget.tokenScale * scale,
            live: p == widget.turn && widget.movable.contains(t),
          ),
        );
      }
    });
    // Nearer tokens in front; the player to move in front of everyone.
    double depth(_Spot s) =>
        s.at.dy +
        (s.live || (widget.walking && s.player == widget.turn) ? 1e5 : 0);
    return spots..sort((a, b) => depth(a).compareTo(depth(b)));
  }

  Widget _token(BuildContext context, _Spot spot, double cell) => _Token(
    key: ValueKey(spot.player * 4 + spot.token),
    spot: spot,
    cell: cell,
    progress: widget.tokens[spot.player][spot.token],
    walking: widget.walking,
    still: MediaQuery.disableAnimationsOf(context),
    ride: widget.ride,
    place: _place,
    label: widget.onToken == null ? null : _label(context, spot),
    onTap: spot.live ? () => widget.onToken?.call(spot.token) : null,
  );

  String _label(BuildContext context, _Spot spot) {
    final words = context.words;
    final color = [
      words.red, words.green, words.yellow, words.blue, //
    ][spot.player];
    return widget.tokens[spot.player].length == 1
        ? '$color ${widget.tokens[spot.player].first}'
        : '$color ${spot.token + 1}';
  }

  Widget _burst(Object key, int player, Offset at, double cell) {
    final reach = cell * 2.4;
    return Positioned(
      key: ObjectKey(key),
      left: at.dx - reach,
      top: at.dy - reach,
      width: reach * 2,
      height: reach * 2,
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 520),
          onEnd: () {
            if (mounted) {
              setState(() => _bursts.removeWhere((b) => b.$1 == key));
            }
          },
          builder: (context, t, _) =>
              CustomPaint(painter: _BurstPainter(t, player)),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  const _BurstPainter(this.t, this.player);

  final double t;
  final int player;

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final middle = size.center(Offset.zero);
    final reach = size.width / 2;
    final out = Curves.easeOutCubic.transform(t);
    final color = playerPaints[player].light.withValues(alpha: 1 - t);
    canvas.drawCircle(
      middle,
      reach * (0.2 + 0.6 * out),
      pen(color, reach * 0.09 * (1 - t) + 1),
    );
    for (var i = 0; i < 8; i++) {
      petals(
        canvas,
        middle +
            Offset.fromDirection(i * pi / 4 + 0.3, reach * (0.3 + 0.6 * out)),
        reach * 0.13 * (1 - t * 0.5),
        4,
        color,
        inner: 0.1,
        turn: t * 3,
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}

/// One token: it is lifted, carried on an arc and set down.
class _Token extends StatefulWidget {
  const _Token({
    super.key,
    required this.spot,
    required this.cell,
    required this.progress,
    required this.walking,
    required this.still,
    required this.ride,
    required this.place,
    required this.label,
    required this.onTap,
  });

  final _Spot spot;
  final double cell;
  final int progress;
  final bool walking;

  /// The phone asks for less motion: every move is instant.
  final bool still;
  final (double, double) Function(double)? Function(int, int)? ride;
  final Offset Function((double, double), double) place;
  final String? label;
  final VoidCallback? onTap;

  @override
  State<_Token> createState() => _TokenState();
}

class _TokenState extends State<_Token> with TickerProviderStateMixin {
  late final AnimationController _go = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 130),
    value: 1,
  );
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final AnimationController _land = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 130),
    value: 1,
  );
  late Offset _from = widget.spot.at;
  late Offset _to = widget.spot.at;
  Offset Function(double)? _path;

  /// Height of the arc, and whether the token turns over on the way.
  double _arc = 0;
  bool _spins = false;
  bool _stepped = false;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Token old) {
    super.didUpdateWidget(old);
    final moved = old.progress != widget.progress;
    if (widget.still || old.cell != widget.cell) {
      _from = _to = widget.spot.at;
      _path = null;
      _go.value = 1;
      _land.value = 1;
    } else if (moved || _to != widget.spot.at) {
      _start(old.progress, moved: moved);
    }
    if (old.walking && !widget.walking && _stepped) {
      _stepped = false;
      if (!widget.still) _land.forward(from: 0);
    }
    _sync();
  }

  void _start(int before, {required bool moved}) {
    final here = _now;
    final ride = moved ? widget.ride?.call(before, widget.progress) : null;
    _from = here;
    _to = widget.spot.at;
    _path = null;
    _arc = 0;
    _spins = false;
    var ms = 160;
    if (ride != null) {
      _path = (t) => widget.place(ride(t), widget.cell);
      ms = widget.progress > before ? 720 : 1120;
    } else if (moved && widget.progress < before) {
      // Sent home: a high flight with one turn in the air.
      _arc = widget.cell * 2.6;
      _spins = true;
      ms = 460;
    } else if (moved) {
      _arc = widget.cell * 0.6;
      _stepped = true;
      ms = 130;
    }
    _go
      ..duration = Duration(milliseconds: ms)
      ..forward(from: 0);
  }

  void _sync() {
    if (widget.spot.live && !widget.still) {
      if (!_hop.isAnimating) _hop.repeat(reverse: true);
    } else {
      _hop
        ..stop()
        ..value = 0;
    }
  }

  Offset get _now {
    final t = _go.value;
    if (t >= 1) return _to;
    final path = _path;
    if (path != null) return path(Curves.easeInOut.transform(t));
    return Offset.lerp(
      _from,
      _to,
      _spins ? Curves.easeInOutCubic.transform(t) : t,
    )!;
  }

  @override
  void dispose() {
    _go.dispose();
    _hop.dispose();
    _land.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.spot.size;
    return AnimatedBuilder(
      animation: Listenable.merge([_go, _hop, _land]),
      builder: (context, _) {
        final t = _go.value;
        final at = _now;
        final lift =
            (t < 1 ? sin(pi * t) * _arc : 0.0) +
            Curves.easeOut.transform(_hop.value) * size * 0.2;
        final squash = _land.value < 1
            ? 0.4 * (1 - _land.value)
            : (t < 1 && _arc > 0 && !_spins ? (t > 0.86 ? 0.12 : -0.12) : 0.0);
        return Positioned(
          left: at.dx - size / 2,
          top: at.dy - size * 0.62,
          width: size,
          height: size,
          child: Semantics(
            label: widget.label,
            button: widget.onTap != null,
            onTap: widget.onTap,
            child: CustomPaint(
              painter: _TokenPainter(
                player: widget.spot.player,
                live: widget.spot.live,
                lift: lift / size,
                squash: squash,
                turn: _spins && t < 1 ? t * 2 * pi : 0,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TokenPainter extends CustomPainter {
  const _TokenPainter({
    required this.player,
    required this.live,
    required this.lift,
    required this.squash,
    required this.turn,
  });

  final int player;
  final bool live;

  /// Height above the board, in token widths.
  final double lift;
  final double squash;
  final double turn;

  @override
  void paint(Canvas canvas, Size size) {
    final half = size.width / 2;
    final ground = Offset(half, half * 1.5);
    canvas.drawOval(
      ovalRect(
        ground,
        half * 0.74 * max(0.4, 1 - lift * 0.3),
        half * 0.3 * max(0.4, 1 - lift * 0.3),
      ),
      fill(const Color(0x66140800)),
    );
    if (live) {
      canvas
        ..drawOval(
          ovalRect(ground, half * 1.06, half * 0.58),
          pen(Room.ink, half * 0.09),
        )
        ..drawOval(
          ovalRect(ground, half * 0.94, half * 0.48),
          pen(Colors.white, half * 0.17),
        );
    }
    canvas
      ..save()
      ..translate(half, half * 1.6 - lift * size.width)
      ..scale(1 + squash * 0.35, 1 - squash * 0.5)
      ..translate(0, -half * 0.6);
    if (turn != 0) canvas.rotate(turn);
    canvas.translate(-half, -half);
    PawnPainter(player, shadow: false).paint(canvas, size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TokenPainter old) =>
      old.player != player ||
      old.live != live ||
      old.lift != lift ||
      old.squash != squash ||
      old.turn != turn;
}
