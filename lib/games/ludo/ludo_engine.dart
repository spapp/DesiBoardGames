/// Rules of Ludo as played in most Indian homes. Pure Dart, no Flutter.
///
/// - A six brings a token out, and gives another roll.
/// - Capturing a token or bringing one home also gives another roll.
/// - Three sixes in a row lose the turn.
/// - Tokens on the eight star squares cannot be captured.
/// - A token needs the exact number to reach home.
library;

import '../race/race.dart';

export '../race/race.dart';

class LudoBoard {
  LudoBoard._();

  static const players = 4;
  static const tokens = 4;
  static const track = 52;

  /// Token progress: -1 in the yard, 0-50 on the track, 51-55 on the home
  /// path, 56 home.
  static const yard = -1;
  static const lastOnTrack = 50;
  static const home = 56;

  static const stars = {0, 8, 13, 21, 26, 34, 39, 47};

  /// The track as (row, column) on the 15 x 15 board, from red's first square.
  static const path = <(int, int)>[
    (6, 1), (6, 2), (6, 3), (6, 4), (6, 5), //
    (5, 6), (4, 6), (3, 6), (2, 6), (1, 6), (0, 6), (0, 7), (0, 8),
    (1, 8), (2, 8), (3, 8), (4, 8), (5, 8), //
    (6, 9), (6, 10), (6, 11), (6, 12), (6, 13), (6, 14), (7, 14), (8, 14),
    (8, 13), (8, 12), (8, 11), (8, 10), (8, 9), //
    (9, 8), (10, 8), (11, 8), (12, 8), (13, 8), (14, 8), (14, 7), (14, 6),
    (13, 6), (12, 6), (11, 6), (10, 6), (9, 6), //
    (8, 5), (8, 4), (8, 3), (8, 2), (8, 1), (8, 0), (7, 0), (6, 0),
  ];

  /// Track square of a token, or null when it is not on the shared track.
  static int? square(int player, int progress) =>
      progress < 0 || progress > lastOnTrack
      ? null
      : (player * 13 + progress) % track;

  /// Centre of a token as (row, column) in squares.
  static (double, double) position(int player, int token, int progress) {
    if (progress == yard) {
      const corner = [(0.0, 0.0), (0.0, 9.0), (9.0, 9.0), (9.0, 0.0)];
      final (r, c) = corner[player];
      return (r + (token < 2 ? 2.1 : 3.9), c + (token.isEven ? 2.1 : 3.9));
    }
    if (progress == home) {
      const middle = [(7.5, 6.6), (6.6, 7.5), (7.5, 8.4), (8.4, 7.5)];
      return middle[player];
    }
    if (progress > lastOnTrack) {
      final step = progress - lastOnTrack; // 1..5
      return switch (player) {
        0 => (7.5, step + 0.5),
        1 => (step + 0.5, 7.5),
        2 => (7.5, 14.5 - step),
        _ => (14.5 - step, 7.5),
      };
    }
    final (r, c) = path[square(player, progress)!];
    return (r + 0.5, c + 0.5);
  }
}

class LudoState extends RaceState {
  const LudoState({
    required super.seats,
    required super.tokens,
    required super.turn,
    super.dice,
    this.sixes = 0,
    super.ranking,
    super.event,
  });

  factory LudoState.start(List<Seat> seats) {
    assert(seats.length == LudoBoard.players);
    assert(seats.where((s) => s != Seat.off).length >= 2);
    return LudoState(
      seats: seats,
      tokens: List.generate(
        LudoBoard.players,
        (_) => List.filled(LudoBoard.tokens, LudoBoard.yard),
      ),
      turn: seats.indexWhere((s) => s != Seat.off),
    );
  }

  /// Sixes thrown in a row.
  final int sixes;

  @override
  int get home => LudoBoard.home;

  LudoState _with({
    List<List<int>>? tokens,
    int? turn,
    int? dice,
    int? sixes,
    List<int>? ranking,
    RaceEvent event = RaceEvent.none,
  }) => LudoState(
    seats: seats,
    tokens: tokens ?? this.tokens,
    turn: turn ?? this.turn,
    dice: dice,
    sixes: sixes ?? this.sixes,
    ranking: ranking ?? this.ranking,
    event: event,
  );

  @override
  List<int> movable(int value) {
    final mine = tokens[turn];
    return [
      for (var t = 0; t < LudoBoard.tokens; t++)
        if (mine[t] == LudoBoard.yard
            ? value == 6
            : mine[t] + value <= LudoBoard.home)
          t,
    ];
  }

  @override
  LudoState roll(int value) {
    if (isOver || dice != null) throw StateError('A roll is not due');
    if (value < 1 || value > 6) throw ArgumentError.value(value);
    final count = value == 6 ? sixes + 1 : 0;
    if (count == 3) {
      return _with(turn: nextPlayer(), sixes: 0, event: RaceEvent.threeSixes);
    }
    if (movable(value).isEmpty) {
      return _with(
        turn: value == 6 ? turn : nextPlayer(),
        sixes: count,
        event: RaceEvent.noMove,
      );
    }
    return _with(dice: value, sixes: count);
  }

  @override
  LudoState move(int token) {
    final value = dice;
    if (value == null) throw StateError('Roll first');
    if (!movable(value).contains(token)) {
      throw ArgumentError('Token $token cannot move $value');
    }
    final next = [
      for (final t in tokens) [...t],
    ];
    final from = next[turn][token];
    final to = from == LudoBoard.yard ? 0 : from + value;
    next[turn][token] = to;

    var event = RaceEvent.none;
    final landed = LudoBoard.square(turn, to);
    if (landed != null && !LudoBoard.stars.contains(landed)) {
      for (var p = 0; p < LudoBoard.players; p++) {
        if (p == turn || seats[p] == Seat.off) continue;
        for (var t = 0; t < LudoBoard.tokens; t++) {
          if (LudoBoard.square(p, next[p][t]) == landed) {
            next[p][t] = LudoBoard.yard;
            event = RaceEvent.capture;
          }
        }
      }
    }
    if (to == LudoBoard.home) event = RaceEvent.tokenHome;

    if (next[turn].every((t) => t == LudoBoard.home)) {
      final order = rankingAfterFinish();
      return _with(
        tokens: next,
        turn: order.length >= playing ? turn : nextPlayer(order),
        sixes: 0,
        ranking: order,
        event: RaceEvent.finished,
      );
    }

    final again = value == 6 || event != RaceEvent.none;
    return _with(
      tokens: next,
      turn: again ? turn : nextPlayer(),
      // Only an unbroken run of sixes counts towards the three-six rule.
      sixes: again && value == 6 ? sixes : 0,
      event: event,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    'seats': [for (final s in seats) s.index],
    'tokens': tokens,
    'turn': turn,
    'dice': dice,
    'sixes': sixes,
    'ranking': ranking,
  };

  factory LudoState.fromJson(Map<String, dynamic> json) => LudoState(
    seats: RaceState.readSeats(json['seats']),
    tokens: RaceState.readTokens(json['tokens']),
    turn: json['turn'] as int,
    dice: json['dice'] as int?,
    sixes: json['sixes'] as int,
    ranking: RaceState.readList(json['ranking']),
  );
}
