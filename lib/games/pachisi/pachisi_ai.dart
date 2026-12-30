import 'pachisi_engine.dart';

/// Chance in 64 of each cowrie throw.
const _chances = {2: 15, 3: 20, 4: 15, 5: 6, 6: 1, 10: 6, 25: 1};

/// Picks the computer's piece from the board and the value already thrown.
int choosePachisiToken(PachisiState state) {
  final options = state.movable(state.dice!);
  var best = options.first;
  double? bestScore;
  for (final token in options) {
    final score = _score(state, token);
    if (bestScore == null || score > bestScore) {
      bestScore = score;
      best = token;
    }
  }
  return best;
}

double _score(PachisiState state, int token) {
  final me = state.turn;
  final from = state.tokens[me][token];
  final to = PachisiState.destination(from, state.dice!);
  var score = to * 0.3;
  if (from == PachisiBoard.waiting) score += 26;
  if (to == PachisiBoard.home) score += 60;
  if (from <= PachisiBoard.ringEnd && to > PachisiBoard.ringEnd) score += 35;

  final landing = PachisiBoard.square(me, to);
  if (landing != null) {
    for (var p = 0; p < RaceState.players; p++) {
      if (p == me || state.seats[p] == Seat.off) continue;
      for (final progress in state.tokens[p]) {
        // The further the rival has come, the more it loses.
        if (PachisiBoard.square(p, progress) == landing) score += 40 + progress;
      }
    }
    score -= _risk(state, landing) * (20 + to);
  }
  final leaving = PachisiBoard.square(me, from);
  if (leaving != null) score += _risk(state, leaving) * (20 + from);
  return score;
}

/// Rough chance that a rival lands on [square] with its next throw.
double _risk(PachisiState state, int square) {
  if (PachisiBoard.isCastle(square)) return 0;
  var chance = 0;
  for (var p = 0; p < RaceState.players; p++) {
    if (p == state.turn || state.seats[p] == Seat.off) continue;
    for (final progress in state.tokens[p]) {
      if (progress < 0) continue;
      for (final MapEntry(key: value, value: weight) in _chances.entries) {
        if (PachisiBoard.square(p, progress + value) == square) {
          chance += weight;
        }
      }
    }
  }
  return (chance / 64).clamp(0, 1).toDouble();
}
