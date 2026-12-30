import 'dart:convert';
import 'dart:math';

import 'package:desi_board_games/games/carrom/carrom_ai.dart';
import 'package:desi_board_games/games/carrom/carrom_engine.dart';
import 'package:desi_board_games/games/carrom/carrom_physics.dart';
import 'package:desi_board_games/widgets/carrom_board.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every piece lies on the board, apart from the others.
void sound(Layout l) {
  for (var i = 0; i < Piece.striker; i++) {
    if (l.gone[i]) continue;
    expect(l.x[i].isFinite && l.y[i].isFinite, isTrue);
    expect(
      l.x[i].abs(),
      lessThanOrEqualTo(CarromTable.half - CarromTable.coin + 0.05),
    );
    expect(
      l.y[i].abs(),
      lessThanOrEqualTo(CarromTable.half - CarromTable.coin + 0.05),
    );
    for (var j = i + 1; j < Piece.striker; j++) {
      if (l.gone[j]) continue;
      final d = sqrt(pow(l.x[i] - l.x[j], 2) + pow(l.y[i] - l.y[j], 2));
      expect(d, greaterThan(CarromTable.coin * 2 - 0.12), reason: '$i and $j');
    }
  }
}

/// A match in which only these pieces are left.
CarromGame only(
  List<int> pieces, {
  CarromMode mode = CarromMode.classic,
  int turn = 0,
}) {
  final g = CarromGame(mode: mode);
  for (var i = 0; i < Piece.striker; i++) {
    g.layout.gone[i] = !pieces.contains(i);
  }
  return g..turn = turn;
}

/// These pieces fall in one strike.
void fall(CarromGame g, List<int> pieces) {
  for (final p in pieces) {
    g.layout.gone[p] = true;
  }
  g.settle(pieces);
  sound(g.layout);
}

final whites = [for (var i = 0; i < 9; i++) i];
final blacks = [for (var i = 9; i < 18; i++) i];
const q = Piece.queen;
const s = Piece.striker;

void main() {
  test('nineteen coins lie in the middle, none on another', () {
    final l = Layout.start();
    sound(l);
    expect(l.gone.where((g) => !g), hasLength(19));
    expect(l.x[q], 0);
    for (var i = 0; i < 18; i++) {
      expect(sqrt(l.x[i] * l.x[i] + l.y[i] * l.y[i]), lessThan(8.5));
    }
  });

  test('strikes come to rest, on the board or in a pocket', () {
    final random = Random(2);
    var coins = 0;
    var longest = 0;
    for (var n = 0; n < 400; n++) {
      final l = Layout.start();
      final x = (random.nextDouble() * 2 - 1) * CarromTable.baseEnd;
      final run = play(
        l,
        Shot(
          side: n % 2,
          x: x,
          angle: random.nextDouble() * 2.6 - 1.3,
          power: random.nextDouble(),
        ),
      );
      sound(l);
      expect(l.gone[s], isTrue);
      longest = max(longest, run.frames.length);
      coins += run.drops.where((d) => d.piece != s).length;
      for (final d in run.drops) {
        expect(d.frame, lessThan(run.frames.length));
      }
    }
    // ignore: avoid_print
    print('CARROM 400 breaks: $coins coins in, longest $longest pictures');
    expect(longest, lessThan(400));
    expect(coins, greaterThan(20));
  });

  test('both sides play on the same table', () {
    final near = Layout.start();
    final far = Layout.start();
    play(near, const Shot(side: 0, x: 5, angle: -0.2, power: 0.9));
    play(far, const Shot(side: 1, x: -5, angle: -0.2, power: 0.9));
    double spread(Layout l) {
      var sum = 0.0;
      for (var i = 0; i < 19; i++) {
        sum += sqrt(l.x[i] * l.x[i] + l.y[i] * l.y[i]);
      }
      return sum / 19;
    }

    expect(spread(near), greaterThan(12));
    expect(spread(far), greaterThan(12));
  });

  test('the aiming line tells where the coin will go', () {
    final g = only([0]);
    g.layout.x[0] = 10;
    g.layout.y[0] = -8;
    // Towards a point that sends the coin to the far right pocket.
    final (px, py) = pocketAt(1);
    final far = sqrt(pow(px - 10, 2) + pow(py + 8, 2));
    const r = CarromTable.coin + CarromTable.striker;
    final tx = 10 - (px - 10) / far * r;
    final ty = -8 - (py + 8) / far * r;
    const x = -4.0;
    final shot = Shot(
      side: 0,
      x: x,
      angle: atan2(tx - x, CarromTable.baseline - ty),
      power: 0.5,
    );
    final aim = aimOf(g.layout, shot);
    expect(aim.coin, 0);
    expect(aim.goX, closeTo((px - 10) / far, 0.02));
    final run = play(g.layout, shot);
    expect(run.drops.map((d) => (d.piece, d.pocket)), contains((0, 1)));
  });

  test('the striker is never put on a coin', () {
    final g = only([0, 1]);
    g.layout
      ..x[0] = 0
      ..y[0] = CarromTable.baseline
      ..x[1] = 3
      ..y[1] = CarromTable.baseline;
    final x = Shot.place(g.layout, 0, 0);
    expect(g.layout.free(x, CarromTable.baseline, CarromTable.striker), isTrue);
    expect(x.abs(), lessThan(8));
  });

  group('rules', () {
    test('own coin strikes again, nothing or the other colour does not', () {
      final g = CarromGame(mode: CarromMode.classic);
      fall(g, [0]);
      expect((g.turn, g.event), (0, CarromEvent.good));
      fall(g, [9]);
      expect((g.turn, g.event), (1, CarromEvent.gaveCoin));
      expect(g.left(1), 8);
      fall(g, []);
      expect((g.turn, g.event), (0, CarromEvent.missed));
      fall(g, [1, 10]);
      expect(g.turn, 0);
    });

    test('the queen is covered at once, by the next strike, or comes back', () {
      final once = CarromGame(mode: CarromMode.classic);
      fall(once, [0, q]);
      expect((once.queenOf, once.covered, once.turn), (0, true, 0));

      final later = CarromGame(mode: CarromMode.classic);
      fall(later, [0]);
      fall(later, [q]);
      expect((later.event, later.turn), (CarromEvent.queen, 0));
      fall(later, [1]);
      expect((later.queenOf, later.covered), (0, true));

      final never = CarromGame(mode: CarromMode.classic);
      fall(never, [0]);
      fall(never, [q]);
      fall(never, []);
      expect((never.event, never.turn), (CarromEvent.queenBack, 1));
      expect(never.layout.gone[q], isFalse);
      expect(never.queenOf, CarromGame.nobody);
    });

    test('no queen before the first own coin', () {
      final g = CarromGame(mode: CarromMode.classic);
      fall(g, [q]);
      expect((g.event, g.turn), (CarromEvent.queenBack, 1));
      expect(g.layout.gone[q], isFalse);
    });

    test('a striker in the pocket costs a coin, or is owed', () {
      final g = CarromGame(mode: CarromMode.classic);
      fall(g, [s]);
      expect((g.due[0], g.turn, g.left(0)), (1, 1, 9));
      g.turn = 0;
      fall(g, [0]);
      expect((g.due[0], g.left(0), g.turn), (0, 9, 0));
      fall(g, [0, 1]);
      fall(g, [2, s]);
      // Two come up: the one of this strike, and one more.
      expect((g.left(0), g.turn, g.event), (8, 0, CarromEvent.foul));
    });

    test('the last coin waits for the queen', () {
      final g = only([0, q, 9]);
      fall(g, [0]);
      expect((g.event, g.over, g.turn), (CarromEvent.tooSoon, false, 1));
      expect(g.left(0), 2);
      expect(g.layout.gone[q], isFalse);

      final both = only([0, q, 9, 10]);
      fall(both, [q, 0]);
      expect((both.winner, both.points[0]), (0, 5));
    });

    test('winning, and giving the match away', () {
      final g = only([0, 9, 10, 11])
        ..queenOf = 1
        ..covered = true;
      fall(g, [0]);
      expect((g.winner, g.points[0]), (0, 3));

      final gift = only([0, 1, 9])
        ..queenOf = 0
        ..covered = true;
      fall(gift, [9]);
      expect(gift.winner, 1);

      final early = only([0, 1, 9, q]);
      fall(early, [9]);
      expect((early.over, early.left(1)), (false, 1));

      final pool = only([0, 9], mode: CarromMode.pool);
      fall(pool, [0]);
      expect(pool.winner, 0);
    });

    test('points: values, cover, foul and 120', () {
      final g = CarromGame(mode: CarromMode.points);
      fall(g, [0, 9]);
      expect((g.points[0], g.turn), (30, 0));
      fall(g, [q]);
      expect((g.points[0], g.event), (30, CarromEvent.queen));
      fall(g, [10]);
      expect((g.points[0], g.covered), (90, true));
      fall(g, [1, s]);
      expect((g.points[0], g.turn, g.layout.gone[1]), (80, 1, false));
      fall(g, [s]);
      expect((g.points[1], g.turn), (0, 0));
      fall(g, [2, 3]);
      expect((g.points[0], g.winner), (120, 0));
    });

    test('a saved match comes back the same', () {
      final g = CarromGame(mode: CarromMode.classic, first: 1)
        ..strike(const Shot(side: 1, x: 2, angle: 0.1, power: 1));
      final text = jsonEncode(g.toJson());
      final again = CarromGame.fromJson(
        jsonDecode(text) as Map<String, dynamic>,
      );
      expect(jsonEncode(again.toJson()), text);
      expect(again.isWhite(1), isTrue);
    });
  });

  test('computers finish their matches, and better ones win more', () {
    // Plays [n] matches; returns the share the first level wins.
    double share(CarromLevel a, CarromLevel b, int n) {
      var won = 0;
      var strikes = 0;
      var coins = 0;
      final clock = Stopwatch()..start();
      for (var i = 0; i < n; i++) {
        final g = CarromGame(mode: CarromMode.values[i % 3], first: i ~/ 3 % 2);
        final random = Random(i);
        while (!g.over && g.strikes < 400) {
          final before = g.layout.gone.where((x) => x).length;
          g.strike(
            chooseStrike(
              CarromQuestion(
                game: g.toJson(),
                level: g.turn == 0 ? a : b,
                seed: random.nextInt(1 << 30),
              ),
            ),
            film: false,
          );
          coins += max(0, g.layout.gone.where((x) => x).length - before);
          sound(g.layout);
        }
        if (!g.over) {
          // ignore: avoid_print
          print('CARROM stuck: ${jsonEncode(g.toJson())}');
        }
        expect(g.over, isTrue, reason: 'match $i, ${g.mode}');
        strikes += g.strikes;
        if (g.winner == 0) won++;
      }
      // ignore: avoid_print
      print(
        'CARROM ${a.name} v ${b.name}: ${won / n}, '
        '${strikes ~/ n} strikes a match, '
        '${(coins / strikes).toStringAsFixed(2)} coins a strike, '
        '${clock.elapsedMilliseconds ~/ strikes} ms to think',
      );
      return won / n;
    }

    share(CarromLevel.easy, CarromLevel.easy, 30);
    expect(share(CarromLevel.medium, CarromLevel.easy, 48), greaterThan(0.58));
    expect(share(CarromLevel.hard, CarromLevel.medium, 48), greaterThan(0.55));
  }, timeout: const Timeout(Duration(minutes: 6)));

  test('all of the table is inside its picture', () {
    for (final (x, y) in const [(-37.0, -37.0), (37.0, 37.0), (37.0, -37.0)]) {
      final p = CarromView.spot(x, y);
      expect(p.dx, inExclusiveRange(0.0, 1.0));
      expect(p.dy, inExclusiveRange(0.0, 1 / CarromView.aspect));
    }
  });
}
