import 'dart:math';
import 'dart:typed_data';

import 'chess_engine.dart';

enum ChessLevel { easy, medium, hard }

/// Everything the computer needs; plain data so it can cross to an isolate.
class ChessQuestion {
  const ChessQuestion({
    required this.moves,
    required this.level,
    required this.seed,
  });

  final List<int> moves;
  final ChessLevel level;
  final int seed;
}

/// Entry point for `compute`: returns the code of a move.
int chooseChessMove(ChessQuestion q) =>
    ChessPlayer(q.level, Random(q.seed)).choose(ChessGame.replay(q.moves)).code;

/// Alpha-beta search that looks further ahead at higher levels. Captures are
/// always followed to their end, so it does not stop in the middle of a trade.
class ChessPlayer {
  ChessPlayer(this.level, this._random);

  final ChessLevel level;
  final Random _random;

  static const _mate = 100000;
  static const _outOfTime = _SearchStopped();

  late ChessBoard _board;
  late Stopwatch _clock;
  late int _budgetMs;
  int _nodes = 0;

  /// Positions on the way here: coming back to one is a draw.
  final List<int> _path = [];

  // What was found for a position before: its key, and score, depth, kind of
  // score and best move packed together.
  static const _slots = 1 << 16;
  final _seenKey = Int64List(_slots);
  final _seen = Int64List(_slots);
  final _history = Int32List(64 * 64);
  final _killers = Int32List(128);

  ChessMove choose(ChessGame game) {
    final moves = [...game.legal];
    if (moves.isEmpty) throw StateError('No moves to choose from');
    if (moves.length == 1) return moves.first;
    moves.shuffle(_random);

    // Easy: often plays the first idea it has.
    if (level == ChessLevel.easy && _random.nextDouble() < 0.25) {
      return moves.first;
    }
    // [noise] makes the lower levels overlook things, as people do.
    final (maxDepth, budget, noise) = switch (level) {
      ChessLevel.easy => (1, 300, 130),
      ChessLevel.medium => (2, 700, 35),
      ChessLevel.hard => (24, 1300, 0),
    };
    _board = game.board.copy();
    _path
      ..clear()
      ..addAll(game.keys);
    _budgetMs = budget;
    _clock = Stopwatch()..start();
    _nodes = 0;

    final slips = [
      for (final _ in moves) noise == 0 ? 0 : _random.nextInt(noise),
    ];
    if (noise > 0) {
      var best = moves.first;
      var top = -_mate * 2;
      try {
        for (final (i, m) in moves.indexed) {
          final score =
              _after(m, maxDepth - 1, -_mate * 2, _mate * 2) + slips[i];
          if (score > top) {
            top = score;
            best = m;
          }
        }
      } on _SearchStopped {
        // Good enough for these levels.
      }
      return best;
    }

    var best = moves.first;
    for (var depth = 1; depth <= maxDepth; depth++) {
      try {
        var alpha = -_mate * 2;
        var top = moves.first;
        for (final m in moves) {
          final score = _after(m, depth - 1, alpha, _mate * 2);
          if (score > alpha) {
            alpha = score;
            top = m;
          }
        }
        best = top;
        // Look at the best move first next time; it prunes far more.
        moves
          ..remove(top)
          ..insert(0, top);
        if (alpha.abs() > _mate - 200) break;
      } on _SearchStopped {
        // The board is left as it was; the last full search still counts.
        break;
      }
    }
    return best;
  }

  int _after(ChessMove m, int depth, int alpha, int beta) {
    _board.make(m);
    final score = -_search(depth, -beta, -alpha, 1);
    _board.unmake();
    return score;
  }

  /// Negamax: the score is from the point of view of the side to move.
  int _search(int depth, int alpha, int beta, int ply) {
    if ((++_nodes & 511) == 0 && _clock.elapsedMilliseconds > _budgetMs) {
      throw _outOfTime;
    }
    final board = _board;
    final key = board.key;
    if (board.quiet >= 100 || board.tooFewPieces) return 0;
    final since = max(0, _path.length - board.quiet);
    for (var i = _path.length - 1; i >= since; i--) {
      if (_path[i] == key) return 0;
    }
    final check = board.inCheck;
    // A check is answered before judging.
    final left = check && ply < 40 ? depth + 1 : depth;
    if (left <= 0) return _trades(alpha, beta, 0);

    var a = alpha;
    var first = 0;
    final slot = key & (_slots - 1);
    if (_seenKey[slot] == key) {
      final found = _seen[slot];
      first = found & 0x7FFF;
      final deep = found >> 15 & 63;
      final kind = found >> 21 & 3;
      final score = (found >> 23) - _mate * 2;
      if (deep >= left && score.abs() < _mate - 200) {
        if (kind == 0) return score;
        if (kind == 1 && score >= beta) return score;
        if (kind == 2 && score <= a) return score;
      }
    }

    final moves = board.reachable();
    _sort(moves, first, ply);
    _path.add(key);
    var best = -_mate * 2;
    var bestMove = 0;
    var tried = 0;
    for (final m in moves) {
      if (!board.tryMake(m)) continue;
      tried++;
      int score;
      if (tried > 4 && left >= 3 && !check && board.squares[m.to].abs() > 1) {
        // Late moves are rarely best: a quick look first.
        score = -_search(left - 2, -a - 1, -a, ply + 1);
        if (score > a) score = -_search(left - 1, -beta, -a, ply + 1);
      } else {
        score = -_search(left - 1, -beta, -a, ply + 1);
      }
      board.unmake();
      if (score > best) {
        best = score;
        bestMove = m.code;
      }
      if (score > a) a = score;
      if (a >= beta) {
        if (board.squares[m.to] == 0) {
          if (ply < 64 && _killers[ply * 2] != m.code) {
            _killers[ply * 2 + 1] = _killers[ply * 2];
            _killers[ply * 2] = m.code;
          }
          _history[m.code & 4095] += left * left;
        }
        break;
      }
    }
    _path.removeLast();
    if (tried == 0) return check ? ply - _mate : 0;
    final kind = best >= beta ? 1 : (best <= alpha ? 2 : 0);
    _seenKey[slot] = key;
    _seen[slot] =
        bestMove | min(left, 63) << 15 | kind << 21 | (best + _mate * 2) << 23;
    return best;
  }

  /// Follows captures until the position is quiet.
  int _trades(int alpha, int beta, int deep) {
    if ((++_nodes & 511) == 0 && _clock.elapsedMilliseconds > _budgetMs) {
      throw _outOfTime;
    }
    final stand = evaluate(_board);
    if (stand >= beta || deep > 8) return stand;
    var a = max(alpha, stand);
    var best = stand;
    final moves = _board.reachable(capturesOnly: true);
    _sort(moves, 0, 0);
    for (final m in moves) {
      // Even winning this piece would not be enough.
      final gain = _worth[_board.squares[m.to].abs()];
      if (m.promotion == 0 && stand + gain + 150 < a) continue;
      if (!_board.tryMake(m)) continue;
      final score = -_trades(-beta, -a, deep + 1);
      _board.unmake();
      if (score > best) best = score;
      if (score > a) a = score;
      if (a >= beta) break;
    }
    return best;
  }

  void _sort(List<ChessMove> moves, int first, int ply) {
    final squares = _board.squares;
    final killer = ply < 64 ? ply * 2 : 0;
    int rank(ChessMove m) {
      if (m.code == first) return 1 << 30;
      final taken = squares[m.to].abs();
      if (taken != 0 || m.promotion == Man.queen) {
        return (1 << 28) +
            (_worth[taken] + _worth[m.promotion]) * 16 -
            _worth[squares[m.from].abs()];
      }
      if (m.code == _killers[killer]) return 1 << 27;
      if (m.code == _killers[killer + 1]) return 1 << 26;
      return min(_history[m.code & 4095], 1 << 25);
    }

    final ranked = [for (final m in moves) (rank(m), m)]
      ..sort((a, b) => b.$1.compareTo(a.$1));
    for (var i = 0; i < moves.length; i++) {
      moves[i] = ranked[i].$2;
    }
  }

  static const _worth = [0, 100, 320, 330, 500, 900, 0];

  // Where each piece likes to stand, seen from White with rank 8 at the top.
  static const _places = [
    <int>[],
    [
      0, 0, 0, 0, 0, 0, 0, 0, //
      70, 70, 70, 70, 70, 70, 70, 70,
      20, 20, 30, 40, 40, 30, 20, 20,
      8, 8, 14, 30, 30, 14, 8, 8,
      0, 0, 6, 26, 26, 2, 0, 0,
      4, -2, -4, 4, 4, -10, -2, 4,
      4, 8, 8, -22, -22, 10, 8, 4,
      0, 0, 0, 0, 0, 0, 0, 0,
    ],
    [
      -50, -40, -30, -30, -30, -30, -40, -50, //
      -40, -20, 0, 0, 0, 0, -20, -40,
      -30, 0, 12, 16, 16, 12, 0, -30,
      -30, 6, 16, 22, 22, 16, 6, -30,
      -30, 2, 16, 20, 20, 16, 2, -30,
      -30, 6, 12, 14, 14, 12, 6, -30,
      -40, -20, 0, 6, 6, 0, -20, -40,
      -50, -36, -30, -30, -30, -30, -36, -50,
    ],
    [
      -20, -10, -10, -10, -10, -10, -10, -20, //
      -10, 0, 0, 0, 0, 0, 0, -10,
      -10, 0, 6, 10, 10, 6, 0, -10,
      -10, 6, 6, 12, 12, 6, 6, -10,
      -10, 2, 12, 12, 12, 12, 2, -10,
      -10, 10, 10, 8, 8, 10, 10, -10,
      -10, 8, 0, 2, 2, 0, 8, -10,
      -20, -10, -14, -10, -10, -14, -10, -20,
    ],
    [
      4, 4, 4, 6, 6, 4, 4, 4, //
      12, 16, 16, 16, 16, 16, 16, 12,
      -4, 0, 0, 0, 0, 0, 0, -4,
      -4, 0, 0, 0, 0, 0, 0, -4,
      -4, 0, 0, 0, 0, 0, 0, -4,
      -4, 0, 0, 0, 0, 0, 0, -4,
      -4, 0, 0, 0, 0, 0, 0, -4,
      -2, 0, 4, 10, 10, 6, 0, -2,
    ],
    [
      -20, -10, -10, -5, -5, -10, -10, -20, //
      -10, 0, 0, 0, 0, 0, 0, -10,
      -10, 0, 5, 5, 5, 5, 0, -10,
      -5, 0, 5, 6, 6, 5, 0, -5,
      -5, 0, 5, 6, 6, 5, 0, -5,
      -10, 5, 5, 5, 5, 5, 0, -10,
      -10, 0, 4, 2, 2, 0, 0, -10,
      -20, -10, -8, 0, -4, -10, -10, -20,
    ],
    [
      -40, -40, -40, -50, -50, -40, -40, -40, //
      -40, -40, -40, -50, -50, -40, -40, -40,
      -40, -40, -40, -50, -50, -40, -40, -40,
      -36, -40, -40, -50, -50, -40, -40, -36,
      -24, -30, -36, -44, -44, -36, -30, -24,
      -14, -20, -24, -26, -26, -24, -20, -14,
      14, 14, -6, -14, -14, -6, 14, 14,
      18, 30, 10, -4, 0, 6, 32, 20,
    ],
    // The king again, once few pieces are left: to the middle.
    [
      -50, -34, -24, -18, -18, -24, -34, -50, //
      -30, -12, 0, 6, 6, 0, -12, -30,
      -24, 0, 18, 26, 26, 18, 0, -24,
      -20, 4, 26, 36, 36, 26, 4, -20,
      -20, 2, 26, 36, 36, 26, 2, -20,
      -24, -2, 16, 24, 24, 16, -2, -24,
      -34, -20, -4, 0, 0, -4, -20, -34,
      -50, -38, -28, -24, -24, -28, -38, -50,
    ],
  ];

  /// How good a position is for the side to move, in hundredths of a pawn.
  static int evaluate(ChessBoard board) {
    final squares = board.squares;
    var score = 0;
    var force = 0;
    var kings = 0;
    var endKings = 0;
    var whiteBishops = 0;
    var blackBishops = 0;
    final whitePawns = List.filled(8, 0);
    final blackPawns = List.filled(8, 0);
    for (var s = 0; s < 64; s++) {
      final man = squares[s];
      if (man == 0) continue;
      final kind = man.abs();
      final place = man > 0 ? s ^ 56 : s;
      final side = man > 0 ? 1 : -1;
      if (kind == Man.king) {
        kings += side * _places[6][place];
        endKings += side * _places[7][place];
        continue;
      }
      score += side * (_worth[kind] + _places[kind][place]);
      switch (kind) {
        case Man.pawn:
          (man > 0 ? whitePawns : blackPawns)[s & 7]++;
        case Man.bishop:
          man > 0 ? whiteBishops++ : blackBishops++;
          force++;
        case Man.knight:
          force++;
        case Man.rook:
          force += 2;
        case Man.queen:
          force += 4;
      }
    }
    if (whiteBishops > 1) score += 30;
    if (blackBishops > 1) score -= 30;
    for (var f = 0; f < 8; f++) {
      if (whitePawns[f] > 1) score -= 14 * (whitePawns[f] - 1);
      if (blackPawns[f] > 1) score += 14 * (blackPawns[f] - 1);
      final lonelyWhite =
          (f == 0 || whitePawns[f - 1] == 0) &&
          (f == 7 || whitePawns[f + 1] == 0);
      final lonelyBlack =
          (f == 0 || blackPawns[f - 1] == 0) &&
          (f == 7 || blackPawns[f + 1] == 0);
      if (lonelyWhite) score -= 12 * whitePawns[f];
      if (lonelyBlack) score += 12 * blackPawns[f];
    }
    final f = min(force, 24);
    score += (kings * f + endKings * (24 - f)) ~/ 24;
    return board.white ? score + 10 : -score + 10;
  }
}

class _SearchStopped implements Exception {
  const _SearchStopped();
}
