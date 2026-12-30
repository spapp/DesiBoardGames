import 'ludo_engine.dart';

/// Picks the computer's token. It sees only the board and the number already
/// rolled, never what will come up next.
int chooseLudoToken(LudoState state) {
  final value = state.dice!;
  final options = state.movable(value);
  var best = options.first;
  var bestScore = -1 << 30;
  for (final token in options) {
    final score = _score(state, token, value);
    if (score > bestScore) {
      bestScore = score;
      best = token;
    }
  }
  return best;
}

int _score(LudoState state, int token, int value) {
  final me = state.turn;
  final from = state.tokens[me][token];
  final to = from == LudoBoard.yard ? 0 : from + value;
  var score = to; // Prefer tokens that are further along.

  if (from == LudoBoard.yard) score += 60;
  if (to == LudoBoard.home) score += 90;
  if (from <= LudoBoard.lastOnTrack && to > LudoBoard.lastOnTrack) score += 45;

  final square = LudoBoard.square(me, to);
  if (square != null) {
    if (LudoBoard.stars.contains(square)) {
      score += 30;
    } else {
      for (var p = 0; p < LudoBoard.players; p++) {
        if (p == me || state.seats[p] == Seat.off) continue;
        for (final progress in state.tokens[p]) {
          if (LudoBoard.square(p, progress) == square) score += 80 + progress;
        }
      }
      score -= _danger(state, square) * (12 + to ~/ 3);
    }
  }
  final leaving = LudoBoard.square(me, from);
  if (leaving != null) {
    if (LudoBoard.stars.contains(leaving)) {
      score -= 12;
    } else {
      score += _danger(state, leaving) * (12 + from ~/ 3);
    }
  }
  return score;
}

/// How many opposing tokens are within one roll behind [square].
int _danger(LudoState state, int square) {
  var count = 0;
  for (var p = 0; p < LudoBoard.players; p++) {
    if (p == state.turn || state.seats[p] == Seat.off) continue;
    for (final progress in state.tokens[p]) {
      final at = LudoBoard.square(p, progress);
      if (at == null) continue;
      final gap = (square - at) % LudoBoard.track;
      if (gap >= 1 && gap <= 6 && progress + gap <= LudoBoard.lastOnTrack) {
        count++;
      }
    }
  }
  return count;
}
