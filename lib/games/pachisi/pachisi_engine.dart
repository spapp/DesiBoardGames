/// Rules of Pachisi with six cowrie shells. Pure Dart, no Flutter.
///
/// - Throws are worth 2 to 6, 10 or 25. A 6, 10 or 25 is a grace: it brings in a
///   new piece and gives another throw.
/// - Each player's very first piece may enter on any throw.
/// - A piece goes down its own arm, once round the board anticlockwise, and back
///   up its own arm. It needs the exact number to finish.
///   From the last square, where only a 1 would fit, any grace brings it in.
/// - Landing on a rival sends it back to the start and gives another throw.
/// - Pieces on the twelve castles are safe, and a rival cannot land there.
library;

import '../race/race.dart';

export '../race/race.dart';

class PachisiBoard {
  PachisiBoard._();

  /// The board is a cross on a 19 x 19 grid.
  static const size = 19;
  static const ring = 68;
  static const waiting = -1;

  /// 0-6 down the arm, 7-75 round the ring, 76-82 back up, 83 home.
  static const ringStart = 7;
  static const ringEnd = 75;
  static const lastSquare = 82;
  static const home = 83;

  static const graces = {6, 10, 25};

  /// Castles, counted from the tip of any arm.
  static bool isCastle(int ringSquare) =>
      const {0, 4, 13}.contains(ringSquare % 17);

  /// Ring square of a piece, or null on its own arm or off the board.
  static int? square(int player, int progress) =>
      progress < ringStart || progress > ringEnd
      ? null
      : (player * 17 + progress - ringStart) % ring;

  /// Turns a place on the bottom arm to the same place on another arm.
  static (int, int) _turn(int player, int row, int col) {
    var r = row;
    var c = col;
    for (var i = 0; i < player; i++) {
      (r, c) = (-c, r);
    }
    return (r + 9, c + 9);
  }

  /// Grid (row, column) of a ring square.
  static (int, int) ringCell(int square) {
    final arm = square ~/ 17;
    final step = square % 17;
    if (step == 0) return _turn(arm, 9, 0);
    if (step <= 8) return _turn(arm, 10 - step, 1);
    return _turn(arm, 1, step - 7);
  }

  /// Grid cell of the [step]th square down a player's own arm, 0-6.
  static (int, int) armCell(int player, int step) => _turn(player, step + 2, 0);

  /// Centre of a piece as (row, column) in squares.
  static (double, double) position(int player, int token, int progress) {
    if (progress == waiting) {
      final (r, c) = _turn(player, 5, -5);
      return (
        r + 0.5 + (token < 2 ? -0.95 : 0.95),
        c + 0.5 + (token.isEven ? -0.95 : 0.95),
      );
    }
    if (progress == home) {
      final (r, c) = _turn(player, 1, 0);
      return (9.5 + (r - 9) * 0.85, 9.5 + (c - 9) * 0.85);
    }
    final onRing = square(player, progress);
    final (r, c) = onRing != null
        ? ringCell(onRing)
        : armCell(player, progress < ringStart ? progress : 82 - progress);
    return (r + 0.5, c + 0.5);
  }
}

class PachisiState extends RaceState {
  const PachisiState({
    required super.seats,
    required super.tokens,
    required super.turn,
    required this.started,
    super.dice,
    super.ranking,
    super.event,
  });

  factory PachisiState.start(List<Seat> seats) {
    assert(seats.length == RaceState.players);
    assert(seats.where((s) => s != Seat.off).length >= 2);
    return PachisiState(
      seats: seats,
      tokens: List.generate(
        RaceState.players,
        (_) => List.filled(RaceState.tokensEach, PachisiBoard.waiting),
      ),
      turn: seats.indexWhere((s) => s != Seat.off),
      started: List.filled(RaceState.players, false),
    );
  }

  /// Players who have brought in their first piece.
  final List<bool> started;

  @override
  int get home => PachisiBoard.home;

  PachisiState _with({
    List<List<int>>? tokens,
    int? turn,
    int? dice,
    List<bool>? started,
    List<int>? ranking,
    RaceEvent event = RaceEvent.none,
  }) => PachisiState(
    seats: seats,
    tokens: tokens ?? this.tokens,
    turn: turn ?? this.turn,
    started: started ?? this.started,
    dice: dice,
    ranking: ranking ?? this.ranking,
    event: event,
  );

  @override
  List<int> movable(int value) => [
    for (var t = 0; t < RaceState.tokensEach; t++)
      if (_canMove(tokens[turn][t], value)) t,
  ];

  /// Where a piece ends up. The smallest throw is 2, so a piece on the last
  /// square would wait for ever; as in the old rules, a grace plays as its 1.
  static int destination(int from, int value) =>
      from == PachisiBoard.lastSquare && PachisiBoard.graces.contains(value)
      ? PachisiBoard.home
      : from + value;

  bool _canMove(int from, int value) {
    if (from == PachisiBoard.home) return false;
    if (from == PachisiBoard.waiting &&
        started[turn] &&
        !PachisiBoard.graces.contains(value)) {
      return false;
    }
    final to = destination(from, value);
    if (to > PachisiBoard.home) return false;
    final square = PachisiBoard.square(turn, to);
    return square == null ||
        !PachisiBoard.isCastle(square) ||
        _rivalsOn(square).isEmpty;
  }

  List<(int, int)> _rivalsOn(int square) => [
    for (var p = 0; p < RaceState.players; p++)
      if (p != turn && seats[p] != Seat.off)
        for (var t = 0; t < RaceState.tokensEach; t++)
          if (PachisiBoard.square(p, tokens[p][t]) == square) (p, t),
  ];

  @override
  PachisiState roll(int value) {
    if (isOver || dice != null) throw StateError('A throw is not due');
    if (value != 25 && value != 10 && (value < 2 || value > 6)) {
      throw ArgumentError.value(value);
    }
    if (movable(value).isEmpty) {
      return _with(
        turn: PachisiBoard.graces.contains(value) ? turn : nextPlayer(),
        event: RaceEvent.noMove,
      );
    }
    return _with(dice: value);
  }

  @override
  PachisiState move(int token) {
    final value = dice;
    if (value == null) throw StateError('Throw first');
    if (!movable(value).contains(token)) {
      throw ArgumentError('Piece $token cannot move $value');
    }
    final next = [
      for (final t in tokens) [...t],
    ];
    // A waiting piece is at -1, so its first step is the first square.
    final to = destination(next[turn][token], value);
    next[turn][token] = to;

    var event = RaceEvent.none;
    final landed = PachisiBoard.square(turn, to);
    if (landed != null) {
      for (final (p, t) in _rivalsOn(landed)) {
        next[p][t] = PachisiBoard.waiting;
        event = RaceEvent.capture;
      }
    }
    if (to == PachisiBoard.home) event = RaceEvent.tokenHome;

    if (next[turn].every((t) => t == PachisiBoard.home)) {
      final order = rankingAfterFinish();
      return _with(
        tokens: next,
        turn: order.length >= playing ? turn : nextPlayer(order),
        ranking: order,
        event: RaceEvent.finished,
      );
    }
    final again =
        PachisiBoard.graces.contains(value) || event == RaceEvent.capture;
    return _with(
      tokens: next,
      turn: again ? turn : nextPlayer(),
      started: [...started]..[turn] = true,
      event: event,
    );
  }

  @override
  Map<String, dynamic> toJson() => {
    'seats': [for (final s in seats) s.index],
    'tokens': tokens,
    'turn': turn,
    'dice': dice,
    'started': started,
    'ranking': ranking,
  };

  factory PachisiState.fromJson(Map<String, dynamic> json) => PachisiState(
    seats: RaceState.readSeats(json['seats']),
    tokens: RaceState.readTokens(json['tokens']),
    turn: json['turn'] as int,
    dice: json['dice'] as int?,
    started: [for (final s in json['started'] as List) s as bool],
    ranking: RaceState.readList(json['ranking']),
  );
}
