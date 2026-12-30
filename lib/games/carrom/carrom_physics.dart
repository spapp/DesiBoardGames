/// The carrom table: sizes, and how struck pieces slide, bounce and fall.
/// Pure Dart, no Flutter. Lengths are in centimetres, as in the laws of the
/// game; (0, 0) is the middle of the board and y grows towards the near side.
library;

import 'dart:math';
import 'dart:typed_data';

abstract final class CarromTable {
  /// Half of the 74 cm playing surface.
  static const half = 37.0;
  static const coin = 1.6;
  static const striker = 2.1;

  /// A little wider than the 4.45 cm of the laws, to suit fingers on glass.
  static const pocket = 2.75;
  static const corner = half - pocket - 0.1;

  /// The middle of the two lines the striker is placed on.
  static const baseline = 25.25;
  static const baseEnd = 21.9;

  static const _coinMass = 5.5;
  static const _strikerMass = 15.0;

  /// The slowing by the board, in cm/s². Calmer than a real powdered board, so
  /// that the eye can follow every coin (the owner found real speed too fast).
  /// Speeds times s and drag times s² keep every path and only slow it down.
  static const drag = 88.0;
  static const _bounce = 0.94;
  static const _cushion = 0.8;
  static const slowest = 32.0;
  static const fastest = 340.0;

  static double radius(int piece) => piece == Piece.striker ? striker : coin;
}

/// Pieces by number: 0-8 white, 9-17 black, then the queen and the striker.
abstract final class Piece {
  static const queen = 18;
  static const striker = 19;
  static const count = 20;

  static bool white(int piece) => piece < 9;
  static bool black(int piece) => piece >= 9 && piece < 18;
}

/// Where every piece is, and which ones are off the board.
class Layout {
  Layout(this.x, this.y, this.gone);

  /// The queen in the middle, six around her and twelve around those.
  factory Layout.start() {
    final x = Float64List(Piece.count);
    final y = Float64List(Piece.count);
    var white = 0;
    var black = 9;
    void put(double angle, double far, {required bool isWhite}) {
      final piece = isWhite ? white++ : black++;
      x[piece] = cos(angle) * far;
      y[piece] = sin(angle) * far;
    }

    const d = CarromTable.coin * 2 + 0.03;
    for (var i = 0; i < 6; i++) {
      put(i * pi / 3 + pi / 6, d, isWhite: i.isEven);
    }
    for (var i = 0; i < 12; i++) {
      put(
        i * pi / 6 + pi / 6,
        i.isEven ? d * 2 : d * sqrt(3),
        isWhite: i.isEven,
      );
    }
    return Layout(
      x,
      y,
      List.filled(Piece.count, false)..[Piece.striker] = true,
    );
  }

  final Float64List x;
  final Float64List y;
  final List<bool> gone;

  Layout copy() =>
      Layout(Float64List.fromList(x), Float64List.fromList(y), [...gone]);

  /// Nothing touches a piece of [radius] at this place.
  bool free(double px, double py, double radius, {int but = -1}) {
    for (var i = 0; i < Piece.striker; i++) {
      if (gone[i] || i == but) continue;
      final dx = x[i] - px;
      final dy = y[i] - py;
      final r = radius + CarromTable.coin + 0.02;
      if (dx * dx + dy * dy < r * r) return false;
    }
    return true;
  }

  /// Puts a piece back as near to the middle as there is room.
  void putBack(int piece) {
    gone[piece] = false;
    for (var far = 0.0; far < 30; far += 0.4) {
      final n = far == 0 ? 1 : (far * 5).ceil();
      for (var i = 0; i < n; i++) {
        final a = i * 2 * pi / n;
        if (free(cos(a) * far, sin(a) * far, CarromTable.coin, but: piece)) {
          x[piece] = cos(a) * far;
          y[piece] = sin(a) * far;
          return;
        }
      }
    }
  }
}

/// How the striker is sent off. [side] 0 plays from the near side, 1 from the
/// far one; [angle] is measured from straight ahead, to the player's right.
class Shot {
  const Shot({
    required this.side,
    required this.x,
    required this.angle,
    required this.power,
  });

  final int side;

  /// Along the baseline, in the board's own direction.
  final double x;
  final double angle;

  /// From 0 to 1.
  final double power;

  static const widest = 1.48;

  double get y => side == 0 ? CarromTable.baseline : -CarromTable.baseline;
  double get dx => side == 0 ? sin(angle) : -sin(angle);
  double get dy => side == 0 ? -cos(angle) : cos(angle);
  double get speed =>
      CarromTable.slowest +
      (CarromTable.fastest - CarromTable.slowest) * power.clamp(0.0, 1.0);

  /// The place on the baseline nearest to [x] where the striker fits.
  static double place(Layout layout, int side, double x) {
    final y = side == 0 ? CarromTable.baseline : -CarromTable.baseline;
    final wish = x.clamp(-CarromTable.baseEnd, CarromTable.baseEnd);
    for (var off = 0.0; off < CarromTable.baseEnd * 2; off += 0.1) {
      for (final p in [wish + off, wish - off]) {
        if (p.abs() <= CarromTable.baseEnd &&
            layout.free(p, y, CarromTable.striker)) {
          return p;
        }
      }
    }
    return wish;
  }
}

/// Something to hear: when, how hard, and what was hit.
typedef Knock = ({int frame, double force, bool cushion});

/// A piece fell into a pocket.
typedef Drop = ({int frame, int piece, int pocket});

/// A strike from start to rest, 60 pictures a second.
class Run {
  Run(this.frames, this.drops, this.knocks);

  /// x and y of every piece, one after the other.
  final List<Float32List> frames;
  final List<Drop> drops;
  final List<Knock> knocks;

  static const rate = 60;

  Duration get length =>
      Duration(milliseconds: frames.length * 1000 ~/ rate + 200);
}

/// The middle of a pocket: 0 and 1 far, 2 and 3 near, left before right.
(double, double) pocketAt(int i) => (
  i.isEven ? -CarromTable.corner : CarromTable.corner,
  i < 2 ? -CarromTable.corner : CarromTable.corner,
);

/// Plays a strike to its end. [layout] is changed to where everything rests;
/// the striker is off the board afterwards. Pictures are kept only on request,
/// as the computer tries many strikes that nobody sees.
Run play(Layout layout, Shot shot, {bool film = true}) {
  const n = Piece.count;
  final x = layout.x;
  final y = layout.y;
  final gone = layout.gone;
  final vx = Float64List(n);
  final vy = Float64List(n);
  gone[Piece.striker] = false;
  x[Piece.striker] = shot.x;
  y[Piece.striker] = shot.y;
  vx[Piece.striker] = shot.dx * shot.speed;
  vy[Piece.striker] = shot.dy * shot.speed;

  final frames = <Float32List>[];
  final drops = <Drop>[];
  final knocks = <Knock>[];
  void picture() {
    if (!film) return;
    final f = Float32List(n * 2);
    for (var i = 0; i < n; i++) {
      f[i * 2] = x[i];
      f[i * 2 + 1] = y[i];
    }
    frames.add(f);
  }

  picture();
  // Twelve seconds is far more than any strike takes.
  for (var frame = 1; frame < 720; frame++) {
    var left = 1.0 / Run.rate;
    var moving = false;
    while (left > 1e-9) {
      var top = 0.0;
      for (var i = 0; i < n; i++) {
        if (!gone[i]) top = max(top, vx[i] * vx[i] + vy[i] * vy[i]);
      }
      if (top == 0) break;
      moving = true;
      // Never further than a third of a coin in one step.
      final dt = min(left, max(0.5 / sqrt(top), 1 / 2000));
      left -= dt;
      for (var i = 0; i < n; i++) {
        if (gone[i] || (vx[i] == 0 && vy[i] == 0)) continue;
        final v = sqrt(vx[i] * vx[i] + vy[i] * vy[i]);
        final slower = v - CarromTable.drag * dt;
        if (slower <= 0) {
          vx[i] = 0;
          vy[i] = 0;
          continue;
        }
        vx[i] *= slower / v;
        vy[i] *= slower / v;
        x[i] += vx[i] * dt;
        y[i] += vy[i] * dt;
        if (_falls(i, x, y)) {
          gone[i] = true;
          vx[i] = 0;
          vy[i] = 0;
          final pocket = (y[i] > 0 ? 2 : 0) + (x[i] > 0 ? 1 : 0);
          drops.add((frame: frame, piece: i, pocket: pocket));
          continue;
        }
        final edge = CarromTable.half - CarromTable.radius(i);
        var hit = 0.0;
        if (x[i].abs() > edge) {
          x[i] = edge * x[i].sign;
          if (vx[i] * x[i] > 0) {
            hit = vx[i].abs();
            vx[i] *= -CarromTable._cushion;
          }
        }
        if (y[i].abs() > edge) {
          y[i] = edge * y[i].sign;
          if (vy[i] * y[i] > 0) {
            hit = max(hit, vy[i].abs());
            vy[i] *= -CarromTable._cushion;
          }
        }
        if (film && hit > 16) {
          knocks.add((frame: frame, force: hit / 190, cushion: true));
        }
      }
      for (var i = 0; i < n; i++) {
        if (gone[i]) continue;
        for (var j = i + 1; j < n; j++) {
          if (gone[j]) continue;
          final dx = x[j] - x[i];
          final dy = y[j] - y[i];
          final r = CarromTable.radius(i) + CarromTable.radius(j);
          final far = dx * dx + dy * dy;
          if (far >= r * r || far == 0) continue;
          final d = sqrt(far);
          final nx = dx / d;
          final ny = dy / d;
          final mi = i == Piece.striker
              ? CarromTable._strikerMass
              : CarromTable._coinMass;
          final mj = j == Piece.striker
              ? CarromTable._strikerMass
              : CarromTable._coinMass;
          final sum = mi + mj;
          // Apart first, the lighter one more, so they do not stick.
          final push = r - d;
          x[i] -= nx * push * mj / sum;
          y[i] -= ny * push * mj / sum;
          x[j] += nx * push * mi / sum;
          y[j] += ny * push * mi / sum;
          final closing = (vx[i] - vx[j]) * nx + (vy[i] - vy[j]) * ny;
          if (closing <= 0) continue;
          final k = (1 + CarromTable._bounce) * closing / sum;
          vx[i] -= k * mj * nx;
          vy[i] -= k * mj * ny;
          vx[j] += k * mi * nx;
          vy[j] += k * mi * ny;
          if (film && closing > 5) {
            knocks.add((frame: frame, force: closing / 190, cushion: false));
          }
        }
      }
    }
    if (!moving) break;
    picture();
  }
  gone[Piece.striker] = true;
  return Run(frames, drops, knocks);
}

/// A piece falls when its middle is over the hole.
bool _falls(int i, Float64List x, Float64List y) {
  final dx = x[i].abs() - CarromTable.corner;
  final dy = y[i].abs() - CarromTable.corner;
  const r = CarromTable.pocket * 0.94;
  return dx * dx + dy * dy < r * r;
}

/// What the aiming line shows: the way of the striker to the first thing it
/// meets, and where a coin it meets will go.
class Aim {
  const Aim(this.path, this.coin, this.goX, this.goY);

  /// Corner points of the way, as x, y pairs; the last is the first touch.
  final List<(double, double)> path;

  /// The piece that is met, or -1.
  final int coin;
  final double goX;
  final double goY;
}

Aim aimOf(Layout layout, Shot shot) {
  var px = shot.x;
  var py = shot.y;
  var dx = shot.dx;
  var dy = shot.dy;
  final path = [(px, py)];
  for (var bounce = 0; bounce < 2; bounce++) {
    var best = double.infinity;
    var coin = -1;
    const r = CarromTable.coin + CarromTable.striker;
    for (var i = 0; i < Piece.striker; i++) {
      if (layout.gone[i]) continue;
      final cx = layout.x[i] - px;
      final cy = layout.y[i] - py;
      final along = cx * dx + cy * dy;
      if (along <= 0) continue;
      final off = cx * cx + cy * cy - along * along;
      if (off >= r * r) continue;
      final t = along - sqrt(r * r - off);
      if (t > 0 && t < best) {
        best = t;
        coin = i;
      }
    }
    const edge = CarromTable.half - CarromTable.striker;
    final wallX = dx == 0 ? double.infinity : (edge * dx.sign - px) / dx;
    final wallY = dy == 0 ? double.infinity : (edge * dy.sign - py) / dy;
    final wall = min(wallX, wallY);
    if (coin >= 0 && best <= wall) {
      px += dx * best;
      py += dy * best;
      path.add((px, py));
      final gx = layout.x[coin] - px;
      final gy = layout.y[coin] - py;
      final d = sqrt(gx * gx + gy * gy);
      return Aim(path, coin, gx / d, gy / d);
    }
    px += dx * wall;
    py += dy * wall;
    path.add((px, py));
    // Into a pocket: the line ends there.
    if (px.abs() > CarromTable.corner - CarromTable.pocket &&
        py.abs() > CarromTable.corner - CarromTable.pocket) {
      break;
    }
    if (wallX < wallY) {
      dx = -dx;
    } else {
      dy = -dy;
    }
  }
  return Aim(path, -1, 0, 0);
}
