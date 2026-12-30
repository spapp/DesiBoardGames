/// What Ludo, Pachisi and Snakes & Ladders share: two to four seats, one throw
/// and one move at a time. Pure Dart, no Flutter.
library;

enum Seat { off, person, computer }

/// What a throw or a move led to, for sounds and messages.
enum RaceEvent {
  none,
  threeSixes,
  noMove,
  capture,
  tokenHome,
  finished,
  snake,
  ladder,
}

abstract class RaceState {
  const RaceState({
    required this.seats,
    required this.tokens,
    required this.turn,
    this.dice,
    this.ranking = const [],
    this.event = RaceEvent.none,
  });

  static const players = 4;
  static const tokensEach = 4;

  final List<Seat> seats;

  /// How far each token has come: -1 waiting, up to [home].
  final List<List<int>> tokens;
  final int turn;

  /// Thrown value waiting for a move; null when a throw is due.
  final int? dice;

  /// Players who have finished, first place first.
  final List<int> ranking;
  final RaceEvent event;

  int get home;
  int get playing => seats.where((s) => s != Seat.off).length;
  bool get isOver => ranking.length >= playing;

  /// Over for the people playing: every person has finished, even if computers
  /// are still racing for the last places.
  bool get isSettled {
    if (isOver) return true;
    for (var p = 0; p < players; p++) {
      if (seats[p] == Seat.person && !ranking.contains(p)) return false;
    }
    return true;
  }

  int nextPlayer([List<int>? finished]) {
    final done = finished ?? ranking;
    var p = turn;
    do {
      p = (p + 1) % players;
    } while (seats[p] == Seat.off || done.contains(p));
    return p;
  }

  /// [ranking] once the player to move has finished. When one player is left,
  /// they take the last place and the game is over.
  List<int> rankingAfterFinish() {
    final order = [...ranking, turn];
    if (order.length == playing - 1) {
      for (var p = 0; p < players; p++) {
        if (seats[p] != Seat.off && !order.contains(p)) order.add(p);
      }
    }
    return order;
  }

  /// Tokens of the player to move that can use [value].
  List<int> movable(int value);

  /// The state after throwing [value]. If no token can move, the turn has
  /// already passed, or the same player throws again.
  RaceState roll(int value);

  /// The state after moving [token] by the thrown value.
  RaceState move(int token);

  /// Where [token] stops walking. Past here a snake or ladder takes over, so
  /// only Snakes & Ladders changes it.
  int stop(int token) => move(token).tokens[turn][token];

  Map<String, dynamic> toJson();

  static List<List<int>> readTokens(Object? json) => [
    for (final row in json! as List) [for (final t in row as List) t as int],
  ];

  static List<Seat> readSeats(Object? json) => [
    for (final s in json! as List) Seat.values[s as int],
  ];

  static List<int> readList(Object? json) => [
    for (final p in json! as List) p as int,
  ];
}
