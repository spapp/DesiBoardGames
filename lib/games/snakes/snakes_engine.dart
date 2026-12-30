/// Rules of Snakes & Ladders (Paramapadam). Pure Dart, no Flutter.
///
/// - One token each. It waits beside the board and any number brings it on.
/// - Stop at the foot of a ladder to climb it, on a snake's head to slide down.
/// - A six gives another roll.
/// - Square 100 needs the exact number.
/// - Any number of tokens can share a square; nobody is sent back.
library;

import 'dart:math';

import '../race/race.dart';

export '../race/race.dart';

class SnakesBoard {
  SnakesBoard._();

  static const start = 0;
  static const last = 100;

  /// Foot to top.
  static const ladders = {
    4: 25, 13: 46, 33: 49, 42: 63, 50: 69, 62: 81, 74: 92, //
  };

  /// Head to tail.
  static const snakes = {
    99: 41, 95: 77, 89: 53, 66: 45, 54: 31, 43: 18, 40: 3, 27: 5, //
  };

  /// Where a token that stops on [square] ends up.
  static int settle(int square) => ladders[square] ?? snakes[square] ?? square;

  /// Centre of a square as (row, column) in squares, 1 at the bottom left and
  /// every second row running back. Waiting tokens stand on the frame.
  static (double, double) position(int player, int square) {
    if (square <= start) return (10.28, 0.55 + player * 0.62);
    final row = (square - 1) ~/ 10;
    final step = (square - 1) % 10;
    return (9.5 - row, (row.isEven ? step : 9 - step) + 0.5);
  }

  /// The body of the snake from [head]: [t] runs from 0 at the head to 1 at
  /// the tail. The board is painted and tokens slide along this same line.
  static (double, double) body(int head, double t) {
    final i = snakes.keys.toList().indexOf(head);
    final (r1, c1) = position(0, head);
    final (r2, c2) = position(0, snakes[head]!);
    final dy = r2 - r1;
    final dx = c2 - c1;
    final length = sqrt(dx * dx + dy * dy);
    final waves = max(1, (length / 2.4).round());
    final bend =
        sin(t * pi * waves + (i.isOdd ? pi : 0)) *
        (0.5 + (i % 3) * 0.14) *
        sin(pi * min(1, t * 1.08));
    return (r1 + dy * t + dx / length * bend, c1 + dx * t - dy / length * bend);
  }

  /// The line up the ladder from [foot].
  static (double, double) rungs(int foot, double t) {
    final (r1, c1) = position(0, foot);
    final (r2, c2) = position(0, ladders[foot]!);
    return (r1 + (r2 - r1) * t, c1 + (c2 - c1) * t);
  }
}

class SnakesState extends RaceState {
  const SnakesState({
    required super.seats,
    required super.tokens,
    required super.turn,
    super.dice,
    super.ranking,
    super.event,
  });

  factory SnakesState.start(List<Seat> seats) {
    assert(seats.length == RaceState.players);
    assert(seats.where((s) => s != Seat.off).length >= 2);
    return SnakesState(
      seats: seats,
      tokens: List.generate(RaceState.players, (_) => [SnakesBoard.start]),
      turn: seats.indexWhere((s) => s != Seat.off),
    );
  }

  factory SnakesState.fromJson(Map<String, dynamic> json) {
    final state = SnakesState(
      seats: RaceState.readSeats(json['seats']),
      tokens: RaceState.readTokens(json['tokens']),
      turn: json['turn'] as int,
      dice: json['dice'] as int?,
      ranking: RaceState.readList(json['ranking']),
    );
    final sound =
        state.seats.length == RaceState.players &&
        state.tokens.length == RaceState.players &&
        state.tokens.every(
          (t) =>
              t.length == 1 &&
              t.first >= SnakesBoard.start &&
              t.first <= SnakesBoard.last,
        ) &&
        state.turn >= 0 &&
        state.turn < RaceState.players &&
        state.seats[state.turn] != Seat.off;
    if (!sound) throw const FormatException('Not a saved game');
    return state;
  }

  @override
  int get home => SnakesBoard.last;

  SnakesState _with({
    List<List<int>>? tokens,
    int? turn,
    int? dice,
    List<int>? ranking,
    RaceEvent event = RaceEvent.none,
  }) => SnakesState(
    seats: seats,
    tokens: tokens ?? this.tokens,
    turn: turn ?? this.turn,
    dice: dice,
    ranking: ranking ?? this.ranking,
    event: event,
  );

  @override
  List<int> movable(int value) =>
      tokens[turn].first + value <= SnakesBoard.last ? const [0] : const [];

  @override
  SnakesState roll(int value) {
    if (isOver || dice != null) throw StateError('A roll is not due');
    if (value < 1 || value > 6) throw ArgumentError.value(value);
    if (movable(value).isEmpty) {
      return _with(
        turn: value == 6 ? turn : nextPlayer(),
        event: RaceEvent.noMove,
      );
    }
    return _with(dice: value);
  }

  @override
  int stop(int token) => tokens[turn][token] + dice!;

  @override
  SnakesState move(int token) {
    final value = dice;
    if (value == null) throw StateError('Roll first');
    if (!movable(value).contains(token)) {
      throw ArgumentError('Token $token cannot move $value');
    }
    final landed = stop(token);
    final to = SnakesBoard.settle(landed);
    final next = [
      for (final (p, t) in tokens.indexed) p == turn ? [to] : [...t],
    ];
    if (to == SnakesBoard.last) {
      final order = rankingAfterFinish();
      return _with(
        tokens: next,
        turn: order.length >= playing ? turn : nextPlayer(order),
        ranking: order,
        event: RaceEvent.finished,
      );
    }
    return _with(
      tokens: next,
      turn: value == 6 ? turn : nextPlayer(),
      event: to > landed
          ? RaceEvent.ladder
          : (to < landed ? RaceEvent.snake : RaceEvent.none),
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    'seats': [for (final s in seats) s.index],
    'tokens': tokens,
    'turn': turn,
    'dice': dice,
    'ranking': ranking,
  };
}
