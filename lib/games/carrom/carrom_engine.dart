import 'dart:math';
import 'dart:typed_data';

import 'carrom_physics.dart';

/// The three ways carrom is played today, on boards and on phones.
enum CarromMode {
  /// White and black, and a queen that has to be covered.
  classic,

  /// Every coin counts for whoever pockets it; first to [CarromGame.goal].
  points,

  /// White and black without the queen.
  pool,
}

/// What a strike led to, for the message line.
enum CarromEvent {
  none,

  /// Own coin in: strike again.
  good,

  /// Nothing in, or only the other side's coin.
  missed,
  gaveCoin,

  /// The queen is in and waits for her cover.
  queen,
  covered,
  queenBack,

  /// The striker went in.
  foul,

  /// The last coin may not go in before the queen is covered.
  tooSoon,
  over,
}

/// A match of carrom: one board, two sides.
class CarromGame {
  CarromGame({required this.mode, this.first = 0, Layout? layout})
    : layout = layout ?? Layout.start(),
      turn = first;

  factory CarromGame.fromJson(Map<String, dynamic> json) {
    List<double> numbers(String key) {
      final list = [for (final v in json[key] as List) (v as num).toDouble()];
      if (list.length != Piece.count) throw FormatException(key);
      return list;
    }

    List<int> two(String key) {
      final list = [for (final v in json[key] as List) v as int];
      if (list.length != 2) throw FormatException(key);
      return list;
    }

    return CarromGame(
        mode: CarromMode.values[json['mode'] as int],
        first: json['first'] as int,
        layout: Layout(
          Float64List.fromList(numbers('x')),
          Float64List.fromList(numbers('y')),
          [for (final v in numbers('gone')) v == 1],
        ),
      )
      ..turn = json['turn'] as int
      ..strikes = json['strikes'] as int
      ..queenOf = json['queenOf'] as int
      ..covered = json['covered'] as bool
      ..winner = json['winner'] as int
      ..due.setAll(0, two('due'))
      ..points.setAll(0, two('points'));
  }

  static const sides = 2;

  /// First to this wins a points match.
  static const goal = 120;
  static const nobody = -1;
  static const drawn = 2;

  final CarromMode mode;

  /// The side that breaks. It has the white coins.
  final int first;
  final Layout layout;
  int turn;
  int strikes = 0;

  /// Who pocketed the queen, and whether she is covered.
  int queenOf = nobody;
  bool covered = false;

  /// Coins a side still owes for fouls made before it had any.
  final List<int> due = [0, 0];

  /// For a points match; in the others filled at the end.
  final List<int> points = [0, 0];

  /// 0 or 1 when the match is won, [drawn], or [nobody].
  int winner = nobody;

  // What the last strike did; not saved.
  CarromEvent event = CarromEvent.none;
  int worth = 0;

  bool get over => winner != nobody;

  Map<String, dynamic> toJson() => {
    'mode': mode.index,
    'first': first,
    'x': layout.x.toList(),
    'y': layout.y.toList(),
    'gone': [for (final g in layout.gone) g ? 1 : 0],
    'turn': turn,
    'strikes': strikes,
    'queenOf': queenOf,
    'covered': covered,
    'winner': winner,
    'due': due,
    'points': points,
  };

  CarromGame copy() =>
      CarromGame(mode: mode, first: first, layout: layout.copy())
        ..turn = turn
        ..strikes = strikes
        ..queenOf = queenOf
        ..covered = covered
        ..winner = winner
        ..due.setAll(0, due)
        ..points.setAll(0, points)
        ..event = event
        ..worth = worth;

  bool isWhite(int side) => side == first;

  /// The first number of a side's nine coins.
  int _from(int side) => isWhite(side) ? 0 : 9;

  bool owns(int side, int piece) =>
      piece >= _from(side) && piece < _from(side) + 9;

  /// Coins of a side still on the board.
  int left(int side) {
    var n = 0;
    for (var i = _from(side); i < _from(side) + 9; i++) {
      if (!layout.gone[i]) n++;
    }
    return n;
  }

  /// Any coin but the queen is on the board.
  int get _coins => left(0) + left(1);

  static int value(int piece) =>
      piece == Piece.queen ? 50 : (Piece.white(piece) ? 20 : 10);

  /// Coins this player may aim at.
  bool wants(int side, int piece) {
    if (layout.gone[piece]) return false;
    if (mode == CarromMode.points) return true;
    if (piece == Piece.queen) {
      return mode == CarromMode.classic && left(side) < 9;
    }
    // The last coin only once the queen is out of the way.
    if (mode == CarromMode.classic &&
        left(side) == 1 &&
        !layout.gone[Piece.queen]) {
      return false;
    }
    return owns(side, piece);
  }

  /// Plays the strike and applies the rules to what fell.
  Run strike(Shot shot, {bool film = true}) {
    assert(!over && shot.side == turn);
    final run = play(layout, shot, film: film);
    strikes++;
    settle([for (final d in run.drops) d.piece]);
    return run;
  }

  /// Applies the rules to what fell in this turn. The pieces are off the
  /// board already.
  void settle(List<int> fell) {
    worth = 0;
    mode == CarromMode.points ? _score(fell) : _judge(fell);
  }

  void _giveBack(int side) {
    for (var i = _from(side); i < _from(side) + 9; i++) {
      if (layout.gone[i]) return layout.putBack(i);
    }
  }

  void _queenBack() {
    queenOf = nobody;
    if (layout.gone[Piece.queen]) layout.putBack(Piece.queen);
  }

  /// One coin back for a foul, now or when there is one.
  void _penalty(int side) {
    if (left(side) < 9) {
      _giveBack(side);
    } else {
      due[side]++;
    }
  }

  void _pass() => turn = 1 - turn;

  void _judge(List<int> fell) {
    final me = turn;
    final mine = [...fell.where((p) => owns(me, p))];
    final theirs = [...fell.where((p) => owns(1 - me, p))];
    final queen = fell.contains(Piece.queen);
    final waiting = queenOf == me && !covered;
    final classic = mode == CarromMode.classic;

    if (fell.contains(Piece.striker)) {
      // Own coins of this strike come back, and one more. Whoever had
      // pocketed one still strikes again, as in the laws.
      event = CarromEvent.foul;
      mine.forEach(layout.putBack);
      if (queen || waiting) _queenBack();
      _penalty(me);
      if (_theyAreDone(theirs)) return;
      if (mine.isEmpty) _pass();
      return;
    }

    var again = mine.isNotEmpty;
    event = again
        ? CarromEvent.good
        : (theirs.isEmpty ? CarromEvent.missed : CarromEvent.gaveCoin);
    if (queen) {
      final allowed = left(me) + mine.length < 9 || mine.isNotEmpty;
      if (!allowed) {
        _queenBack();
        event = CarromEvent.queenBack;
      } else {
        queenOf = me;
        covered = mine.isNotEmpty;
        event = covered ? CarromEvent.covered : CarromEvent.queen;
        again = true;
      }
    } else if (waiting) {
      if (mine.isNotEmpty) {
        covered = true;
        event = CarromEvent.covered;
      } else {
        _queenBack();
        event = CarromEvent.queenBack;
      }
    }

    if (left(me) == 0) {
      if (!classic || covered) return _win(me);
      // The queen has to go first: the coin comes back, and one more.
      _giveBack(me);
      _penalty(me);
      _queenBack();
      event = CarromEvent.tooSoon;
      return _pass();
    }
    if (_theyAreDone(theirs)) return;
    while (due[me] > 0 && left(me) < 9) {
      due[me]--;
      _giveBack(me);
    }
    if (!again) _pass();
  }

  /// This side pocketed the other side's last coin.
  bool _theyAreDone(List<int> theirs) {
    final other = 1 - turn;
    if (theirs.isEmpty || left(other) > 0) return false;
    if (mode != CarromMode.classic || covered) {
      _win(other);
      return true;
    }
    layout.putBack(theirs.last);
    return false;
  }

  void _win(int side) {
    winner = side;
    event = CarromEvent.over;
    points[side] =
        left(1 - side) +
        (mode == CarromMode.classic && queenOf == side ? 3 : 0);
  }

  void _score(List<int> fell) {
    final me = turn;
    final coins = [
      ...fell.where((p) => p != Piece.striker && p != Piece.queen),
    ];
    final queen = fell.contains(Piece.queen);
    final waiting = queenOf == me && !covered;
    if (fell.contains(Piece.striker)) {
      event = CarromEvent.foul;
      coins.forEach(layout.putBack);
      if (queen || waiting) _queenBack();
      worth = -min(10, points[me]);
      points[me] += worth;
      return _pass();
    }
    for (final c in coins) {
      worth += value(c);
    }
    var again = coins.isNotEmpty;
    event = again ? CarromEvent.good : CarromEvent.missed;
    if (queen || waiting) {
      // With no coin left to cover her, she counts by herself.
      if (coins.isNotEmpty || _coins == 0) {
        queenOf = me;
        covered = true;
        worth += value(Piece.queen);
        event = CarromEvent.covered;
      } else if (queen) {
        queenOf = me;
        event = CarromEvent.queen;
        again = true;
      } else {
        _queenBack();
        event = CarromEvent.queenBack;
      }
    }
    points[me] += worth;
    if (points[me] >= goal) {
      winner = me;
    } else if (_coins == 0 && layout.gone[Piece.queen]) {
      winner = points[0] == points[1] ? drawn : (points[0] > points[1] ? 0 : 1);
    }
    if (over) {
      event = CarromEvent.over;
      return;
    }
    if (!again) _pass();
  }
}
