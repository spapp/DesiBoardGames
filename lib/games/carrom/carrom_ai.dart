import 'dart:math';

import 'carrom_engine.dart';
import 'carrom_physics.dart';

enum CarromLevel { easy, medium, hard }

class CarromQuestion {
  const CarromQuestion({
    required this.game,
    required this.level,
    required this.seed,
  });

  /// As [CarromGame.toJson], so that it can go to another thread.
  final Map<String, dynamic> game;
  final CarromLevel level;
  final int seed;
}

/// Finds a strike. It plays promising ones out with the same physics as the
/// player gets, takes the best, and then its hand shakes a little: more on the
/// easy level. It never sees or changes what will happen to its strike.
Shot chooseStrike(CarromQuestion q) {
  final game = CarromGame.fromJson(q.game);
  final random = Random(q.seed);
  final side = game.turn;
  final (tries, shake, looks) = switch (q.level) {
    CarromLevel.easy => (14, 0.034, 1),
    CarromLevel.medium => (40, 0.013, 1),
    CarromLevel.hard => (150, 0.004, 3),
  };
  if (game.strikes == 0) return _shaken(_opening(game, random), shake, random);

  final ideas = _ideas(game, side)..sort((a, b) => a.$2.compareTo(b.$2));
  final shots = [for (final (s, _) in ideas.take(tries)) s];
  // Some free strikes for when nothing is open.
  while (shots.length < tries ~/ 2) {
    final x = Shot.place(
      game.layout,
      side,
      (random.nextDouble() * 2 - 1) * CarromTable.baseEnd,
    );
    final targets = [
      for (var i = 0; i < Piece.striker; i++)
        if (game.wants(side, i)) i,
    ];
    final t = targets[random.nextInt(targets.length)];
    final tx = game.layout.x[t] + random.nextDouble() * 2 - 1;
    final ty = game.layout.y[t];
    // Straight at it, or off a cushion: a coin behind the line can only be
    // reached that way. The cushion works like a mirror.
    const mirror = 2 * (CarromTable.half - CarromTable.striker);
    final ahead = side == 0 ? -1 : 1;
    final behind = (ty - _line(side)) * ahead < 3;
    final way = behind ? 1 + random.nextInt(3) : random.nextInt(5);
    shots.add(
      Shot(
        side: side,
        x: x,
        angle: switch (way) {
          1 => _angleTo(side, x, tx, ahead * mirror - ty),
          2 => _angleTo(
            side,
            x,
            behind ? -mirror - tx : mirror - tx,
            behind ? ahead * mirror - ty : ty,
          ),
          3 when behind => _angleTo(side, x, mirror - tx, ahead * mirror - ty),
          _ => _angleTo(side, x, tx, ty),
        },
        power: (way == 1 || behind ? 0.5 : 0.35) + random.nextDouble() * 0.5,
      ),
    );
  }

  Shot best = shots.first;
  var most = -double.infinity;
  for (final s in shots) {
    var sum = _worth(game, s);
    for (var i = 1; i < looks && sum > 0; i++) {
      // A steady strike is better than a lucky one.
      sum += _worth(game, _shaken(s, shake * 1.5, random));
    }
    if (sum > most) {
      most = sum;
      best = s;
    }
  }
  return _shaken(best, shake, random);
}

double _line(int side) =>
    side == 0 ? CarromTable.baseline : -CarromTable.baseline;

/// The break: hard, a little to one side of the middle.
Shot _opening(CarromGame game, Random random) {
  final x = (random.nextBool() ? 1 : -1) * (3 + random.nextDouble() * 6);
  return Shot(
    side: game.turn,
    x: x,
    angle: _angleTo(game.turn, x, random.nextDouble() * 1.6 - 0.8, 0),
    power: 0.86 + random.nextDouble() * 0.14,
  );
}

Shot _shaken(Shot s, double by, Random random) {
  double bell() =>
      random.nextDouble() + random.nextDouble() + random.nextDouble() - 1.5;
  return Shot(
    side: s.side,
    x: s.x,
    angle: (s.angle + bell() * by * 1.6).clamp(-Shot.widest, Shot.widest),
    power: (s.power * (1 + bell() * by * 5)).clamp(0.05, 1.0),
  );
}

/// The angle of the way from the baseline to a point.
double _angleTo(int side, double x, double tx, double ty) {
  final y = side == 0 ? CarromTable.baseline : -CarromTable.baseline;
  final dx = side == 0 ? tx - x : x - tx;
  final dy = side == 0 ? y - ty : ty - y;
  return atan2(dx, dy).clamp(-Shot.widest, Shot.widest);
}

/// Strikes that send a wanted coin straight to a pocket, with a guess at how
/// hard each one is.
List<(Shot, double)> _ideas(CarromGame game, int side) {
  final l = game.layout;
  final base = side == 0 ? CarromTable.baseline : -CarromTable.baseline;
  final found = <(Shot, double)>[];
  for (var c = 0; c < Piece.striker; c++) {
    if (!game.wants(side, c)) continue;
    for (var p = 0; p < 4; p++) {
      final (px, py) = pocketAt(p);
      final gx = px - l.x[c];
      final gy = py - l.y[c];
      final far = sqrt(gx * gx + gy * gy);
      if (far < 0.1) continue;
      if (!_clear(l, l.x[c], l.y[c], px, py, CarromTable.coin * 2, c)) continue;
      // Where the striker has to be when it touches the coin.
      const r = CarromTable.coin + CarromTable.striker;
      final tx = l.x[c] - gx / far * r;
      final ty = l.y[c] - gy / far * r;
      if (max(tx.abs(), ty.abs()) > CarromTable.half - CarromTable.striker) {
        continue;
      }
      for (var k = -8; k <= 8; k++) {
        final x = k * CarromTable.baseEnd / 8;
        if (!l.free(x, base, CarromTable.striker)) {
          continue;
        }
        final sx = tx - x;
        final sy = ty - base;
        final way = sqrt(sx * sx + sy * sy);
        if (way < 0.5) continue;
        final straight = (sx * gx + sy * gy) / (way * far);
        if (straight < 0.25) continue;
        final angle = _angleTo(side, x, tx, ty);
        if (angle.abs() > Shot.widest - 0.01) continue;
        if (!_clear(l, x, base, tx, ty, r, c)) continue;
        // Enough speed for the coin to arrive, and some to spare.
        final need = sqrt(2 * CarromTable.drag * far) * 1.35;
        final start = sqrt(
          pow(need / (1.42 * straight), 2) + 2 * CarromTable.drag * way,
        );
        final power =
            ((start - CarromTable.slowest) /
                    (CarromTable.fastest - CarromTable.slowest))
                .clamp(0.12, 1.0);
        final hard = (far + way * 0.4) / straight / straight;
        found.add((
          Shot(side: side, x: x, angle: angle, power: power),
          c == Piece.queen ? hard * 0.8 : hard,
        ));
      }
    }
  }
  return found;
}

/// Nothing lies on the way of something [wide] from its middle to the edges of
/// what it passes.
bool _clear(
  Layout l,
  double ax,
  double ay,
  double bx,
  double by,
  double wide,
  int but,
) {
  final dx = bx - ax;
  final dy = by - ay;
  final long = sqrt(dx * dx + dy * dy);
  for (var i = 0; i < Piece.striker; i++) {
    if (l.gone[i] || i == but) continue;
    final cx = l.x[i] - ax;
    final cy = l.y[i] - ay;
    final along = (cx * dx + cy * dy) / long;
    if (along <= 0 || along >= long) continue;
    final off = (cx * dy - cy * dx).abs() / long;
    if (off < wide * 0.97) return false;
  }
  return true;
}

double _worth(CarromGame before, Shot shot) {
  final me = before.turn;
  final g = before.copy()..strike(shot, film: false);
  if (g.over) return g.winner == me ? 1000 : -1000;
  var sum = 0.0;
  if (g.mode == CarromMode.points) {
    sum += (g.points[me] - before.points[me]) * 1.0;
  } else {
    sum += (before.left(me) - g.left(me)) * 12;
    sum -= (before.left(1 - me) - g.left(1 - me)) * 9;
    sum -= (g.due[me] - before.due[me]) * 12;
  }
  if (g.event == CarromEvent.queen) sum += 8;
  if (g.event == CarromEvent.covered) sum += 22;
  if (g.event == CarromEvent.foul) sum -= 8;
  if (g.turn == me) sum += 6;
  // Coins near a pocket are half the work done.
  for (var i = 0; i < Piece.striker; i++) {
    if (g.layout.gone[i] || i == Piece.queen) continue;
    final dx = g.layout.x[i].abs() - CarromTable.corner;
    final dy = g.layout.y[i].abs() - CarromTable.corner;
    final near = max(0.0, 1 - sqrt(dx * dx + dy * dy) / 26);
    final good = g.mode == CarromMode.points
        ? (g.turn == me ? 1 : -1)
        : (g.owns(me, i) ? 1 : -1);
    sum += near * good * 1.2;
  }
  return sum;
}
