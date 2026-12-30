import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

/// Kinds of piece. White pieces are stored as these numbers, black ones as
/// their negatives, and an empty square as 0.
abstract final class Man {
  static const pawn = 1;
  static const knight = 2;
  static const bishop = 3;
  static const rook = 4;
  static const queen = 5;
  static const king = 6;

  static const letters = ' PNBRQK';
}

/// A move in one number: from, to, and the piece a pawn turns into.
extension type const ChessMove(int code) {
  const ChessMove.of(int from, int to, [int promotion = 0])
    : this(from | to << 6 | promotion << 12);

  int get from => code & 63;
  int get to => code >> 6 & 63;
  int get promotion => code >> 12;
}

/// Square numbers go from a1 (0) along the rank to h8 (63).
int squareOf(int file, int rank) => rank * 8 + file;

String squareName(int square) =>
    '${'abcdefgh'[square & 7]}${(square >> 3) + 1}';

/// A position that moves can be made on and taken back from, with every rule:
/// castling, en passant, promotion, and no move that leaves the king in check.
class ChessBoard {
  ChessBoard.empty();

  factory ChessBoard.start() => ChessBoard.fen(startFen);

  /// Reads the usual one-line notation of a position.
  factory ChessBoard.fen(String fen) {
    final board = ChessBoard.empty();
    final parts = fen.split(' ');
    var rank = 7;
    var file = 0;
    for (final c in parts[0].split('')) {
      if (c == '/') {
        rank--;
        file = 0;
        continue;
      }
      final gap = int.tryParse(c);
      if (gap != null) {
        file += gap;
        continue;
      }
      final man = Man.letters.indexOf(c.toUpperCase());
      board.squares[squareOf(file, rank)] = c == c.toUpperCase() ? man : -man;
      file++;
    }
    board
      ..white = parts[1] == 'w'
      ..castling = [
        for (final (i, c) in 'KQkq'.split('').indexed)
          if (parts[2].contains(c)) 1 << i,
      ].fold(0, (a, b) => a | b)
      ..passing = parts[3] == '-'
          ? -1
          : squareOf(
              'abcdefgh'.indexOf(parts[3][0]),
              int.parse(parts[3][1]) - 1,
            )
      ..quiet = parts.length > 4 ? int.parse(parts[4]) : 0
      ..key = board._fullKey();
    return board;
  }

  static const startFen =
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

  final Int8List squares = Int8List(64);
  bool white = true;

  /// Which castlings are still allowed: K 1, Q 2, k 4, q 8.
  int castling = 0;

  /// The square a pawn has just jumped over, if a rival pawn stands ready to
  /// take it there; otherwise -1.
  int passing = -1;

  /// Moves by either side since a capture or a pawn move.
  int quiet = 0;

  /// The same number for the same position, to spot repeats.
  int key = 0;

  final List<int> _undo = [];

  ChessBoard copy() => ChessBoard.empty()
    ..squares.setAll(0, squares)
    ..white = white
    ..castling = castling
    ..passing = passing
    ..quiet = quiet
    ..key = key;

  static final _keys = () {
    final random = Random(20261230);
    int next() =>
        random.nextInt(1 << 31) << 32 ^
        random.nextInt(1 << 31) << 8 ^
        random.nextInt(1 << 31);
    return List.generate(13 * 64 + 16 + 65 + 1, (_) => next());
  }();
  static int _manKey(int man, int square) => _keys[(man + 6) * 64 + square];
  static int _castleKey(int castling) => _keys[13 * 64 + castling];
  static int _passKey(int square) => _keys[13 * 64 + 16 + square + 1];
  static final int _blackKey = _keys.last;

  int _fullKey() {
    var k = _castleKey(castling) ^ _passKey(passing);
    if (!white) k ^= _blackKey;
    for (var s = 0; s < 64; s++) {
      if (squares[s] != 0) k ^= _manKey(squares[s], s);
    }
    return k;
  }

  void _put(int square, int man) {
    final before = squares[square];
    if (before != 0) key ^= _manKey(before, square);
    if (man != 0) key ^= _manKey(man, square);
    squares[square] = man;
  }

  /// A king or rook that moves, or a rook that is taken, ends castling there.
  static int _castleLoss(int square) => switch (square) {
    0 => 2,
    4 => 3,
    7 => 1,
    56 => 8,
    60 => 12,
    63 => 4,
    _ => 0,
  };

  void make(ChessMove move) {
    final from = move.from;
    final to = move.to;
    final man = squares[from];
    final kind = man.abs();
    var taken = squares[to];
    final enPassant = kind == Man.pawn && taken == 0 && (from & 7) != (to & 7);
    if (enPassant) taken = white ? -Man.pawn : Man.pawn;
    _undo
      ..add(move.code)
      ..add((taken + 6) | (enPassant ? 16 : 0))
      ..add(castling | (passing + 1) << 4)
      ..add(quiet)
      ..add(key);

    key ^= _castleKey(castling) ^ _passKey(passing) ^ _blackKey;
    if (enPassant) _put(to + (white ? -8 : 8), 0);
    _put(from, 0);
    _put(
      to,
      move.promotion == 0 ? man : (white ? move.promotion : -move.promotion),
    );
    if (kind == Man.king && (to - from).abs() == 2) {
      final corner = to > from ? to + 1 : to - 2;
      final rook = squares[corner];
      _put(corner, 0);
      _put((from + to) ~/ 2, rook);
    }
    castling &= ~(_castleLoss(from) | _castleLoss(to));
    quiet = kind == Man.pawn || taken != 0 ? 0 : quiet + 1;
    passing = -1;
    if (kind == Man.pawn && (to - from).abs() == 16) {
      final rival = white ? -Man.pawn : Man.pawn;
      final ready =
          ((to & 7) > 0 && squares[to - 1] == rival) ||
          ((to & 7) < 7 && squares[to + 1] == rival);
      if (ready) passing = (from + to) ~/ 2;
    }
    white = !white;
    key ^= _castleKey(castling) ^ _passKey(passing);
  }

  void unmake() {
    key = _undo.removeLast();
    quiet = _undo.removeLast();
    final state = _undo.removeLast();
    final loot = _undo.removeLast();
    final move = ChessMove(_undo.removeLast());
    castling = state & 15;
    passing = (state >> 4) - 1;
    white = !white;
    final from = move.from;
    final to = move.to;
    final man = move.promotion == 0
        ? squares[to]
        : (white ? Man.pawn : -Man.pawn);
    final taken = (loot & 15) - 6;
    squares[from] = man;
    if (loot & 16 != 0) {
      squares[to] = 0;
      squares[to + (white ? -8 : 8)] = taken;
    } else {
      squares[to] = taken;
    }
    if (man.abs() == Man.king && (to - from).abs() == 2) {
      final corner = to > from ? to + 1 : to - 2;
      final middle = (from + to) ~/ 2;
      squares[corner] = squares[middle];
      squares[middle] = 0;
    }
  }

  // Steps as (files, ranks), worked out once for every square.
  static const _straight = [(1, 0), (-1, 0), (0, 1), (0, -1)];
  static const _slanted = [(1, 1), (1, -1), (-1, 1), (-1, -1)];
  static const _hops = [
    (1, 2), (2, 1), (2, -1), (1, -2), //
    (-1, -2), (-2, -1), (-2, 1), (-1, 2),
  ];
  static List<List<int>> _near(List<(int, int)> steps) => [
    for (var s = 0; s < 64; s++)
      [
        for (final (f, r) in steps)
          if (_inside((s & 7) + f, (s >> 3) + r)) s + f + r * 8,
      ],
  ];
  static List<List<List<int>>> _far(List<(int, int)> steps) => [
    for (var s = 0; s < 64; s++)
      [
        for (final (f, r) in steps)
          [
            for (var n = 1; _inside((s & 7) + f * n, (s >> 3) + r * n); n++)
              s + (f + r * 8) * n,
          ],
      ],
  ];
  static bool _inside(int file, int rank) =>
      file >= 0 && file < 8 && rank >= 0 && rank < 8;

  static final _knight = _near(_hops);
  static final _king = _near(const [..._straight, ..._slanted]);
  static final _rook = _far(_straight);
  static final _bishop = _far(_slanted);

  /// Whether that side could take on [square].
  bool attacked(int square, {required bool byWhite}) {
    final side = byWhite ? 1 : -1;
    for (final s in _knight[square]) {
      if (squares[s] == Man.knight * side) return true;
    }
    for (final s in _king[square]) {
      if (squares[s] == Man.king * side) return true;
    }
    final behind = square - 8 * side;
    if (behind >= 0 && behind < 64) {
      final file = square & 7;
      if (file > 0 && squares[behind - 1] == Man.pawn * side) return true;
      if (file < 7 && squares[behind + 1] == Man.pawn * side) return true;
    }
    for (final (rays, kind) in [(_rook, Man.rook), (_bishop, Man.bishop)]) {
      for (final ray in rays[square]) {
        for (final s in ray) {
          final man = squares[s];
          if (man == 0) continue;
          if (man == kind * side || man == Man.queen * side) return true;
          break;
        }
      }
    }
    return false;
  }

  int kingSquare({required bool white}) =>
      squares.indexOf(white ? Man.king : -Man.king);

  bool get inCheck => attacked(kingSquare(white: white), byWhite: !white);

  /// Moves by the way each piece walks; some may leave the king in check.
  List<ChessMove> reachable({bool capturesOnly = false}) {
    final moves = <ChessMove>[];
    final side = white ? 1 : -1;
    void go(int from, int to) {
      final there = squares[to] * side;
      if (there > 0 || (capturesOnly && there == 0)) return;
      moves.add(ChessMove.of(from, to));
    }

    void pawn(int from, int to) {
      if (to >> 3 == 0 || to >> 3 == 7) {
        for (var p = Man.queen; p >= Man.knight; p--) {
          moves.add(ChessMove.of(from, to, p));
        }
      } else {
        moves.add(ChessMove.of(from, to));
      }
    }

    for (var s = 0; s < 64; s++) {
      final man = squares[s] * side;
      if (man <= 0) continue;
      switch (man) {
        case Man.pawn:
          final ahead = s + 8 * side;
          final file = s & 7;
          if (squares[ahead] == 0) {
            final last = ahead >> 3 == 0 || ahead >> 3 == 7;
            if (!capturesOnly || last) pawn(s, ahead);
            final home = s >> 3 == (white ? 1 : 6);
            if (home && !capturesOnly && squares[ahead + 8 * side] == 0) {
              moves.add(ChessMove.of(s, ahead + 8 * side));
            }
          }
          for (final f in const [-1, 1]) {
            if (file + f < 0 || file + f > 7) continue;
            final to = ahead + f;
            if (squares[to] * side < 0 || to == passing) pawn(s, to);
          }
        case Man.knight:
          for (final to in _knight[s]) {
            go(s, to);
          }
        case Man.king:
          for (final to in _king[s]) {
            go(s, to);
          }
          if (!capturesOnly) _castles(s, moves);
        default:
          for (final rays in [
            if (man != Man.bishop) _rook[s],
            if (man != Man.rook) _bishop[s],
          ]) {
            for (final ray in rays) {
              for (final to in ray) {
                go(s, to);
                if (squares[to] != 0) break;
              }
            }
          }
      }
    }
    return moves;
  }

  void _castles(int king, List<ChessMove> moves) {
    final rights = white ? castling : castling >> 2;
    if (rights & 3 == 0 || attacked(king, byWhite: !white)) return;
    if (rights & 1 != 0 &&
        squares[king + 1] == 0 &&
        squares[king + 2] == 0 &&
        !attacked(king + 1, byWhite: !white)) {
      moves.add(ChessMove.of(king, king + 2));
    }
    if (rights & 2 != 0 &&
        squares[king - 1] == 0 &&
        squares[king - 2] == 0 &&
        squares[king - 3] == 0 &&
        !attacked(king - 1, byWhite: !white)) {
      moves.add(ChessMove.of(king, king - 2));
    }
  }

  /// Makes the move, unless it would leave its own king in check.
  bool tryMake(ChessMove move) {
    make(move);
    if (!attacked(kingSquare(white: !white), byWhite: white)) return true;
    unmake();
    return false;
  }

  /// Every move the rules allow.
  List<ChessMove> moves() => [
    for (final m in reachable())
      if (tryMake(m)) _back(m),
  ];

  ChessMove _back(ChessMove m) {
    unmake();
    return m;
  }

  /// Nobody could ever give mate with what is left.
  bool get tooFewPieces {
    var minor = 0;
    final bishopShades = <int>{};
    var knights = 0;
    for (var s = 0; s < 64; s++) {
      switch (squares[s].abs()) {
        case 0 || Man.king:
          break;
        case Man.knight:
          minor++;
          knights++;
        case Man.bishop:
          minor++;
          bishopShades.add((s + (s >> 3)) & 1);
        default:
          return false;
      }
    }
    return minor <= 1 || (knights == 0 && bishopShades.length == 1);
  }
}

enum ChessResult {
  whiteWins,
  blackWins,
  stalemate,
  repeated,
  fiftyMoves,
  tooFewPieces;

  bool get draw => this != whiteWins && this != blackWins;
}

/// A match: its moves, the position they lead to, and how it ended, if it did.
@immutable
class ChessGame {
  const ChessGame._(this.moves, this.board, this.keys, this.legal, this.result);

  factory ChessGame.start() =>
      ChessGame._from(const [], ChessBoard.start(), [ChessBoard.start().key]);

  /// A match that begins from another position.
  @visibleForTesting
  factory ChessGame.at(ChessBoard board) =>
      ChessGame._from(const [], board, [board.key]);

  /// Plays saved moves again. Throws if one of them is not allowed.
  factory ChessGame.replay(List<int> codes) {
    final board = ChessBoard.start();
    final keys = [board.key];
    for (final code in codes) {
      final move = ChessMove(code);
      if (!board.reachable().contains(move) || !board.tryMake(move)) {
        throw FormatException('Not a chess move', code);
      }
      keys.add(board.key);
    }
    return ChessGame._from([for (final c in codes) ChessMove(c)], board, keys);
  }

  factory ChessGame._from(
    List<ChessMove> moves,
    ChessBoard board,
    List<int> keys,
  ) {
    final legal = board.moves();
    final ChessResult? result;
    if (legal.isEmpty) {
      result = !board.inCheck
          ? ChessResult.stalemate
          : (board.white ? ChessResult.blackWins : ChessResult.whiteWins);
    } else if (board.tooFewPieces) {
      result = ChessResult.tooFewPieces;
    } else if (keys.where((k) => k == board.key).length >= 3) {
      result = ChessResult.repeated;
    } else if (board.quiet >= 100) {
      result = ChessResult.fiftyMoves;
    } else {
      result = null;
    }
    return ChessGame._(moves, board, keys, legal, result);
  }

  final List<ChessMove> moves;

  /// Only to be read: [play] works on a copy.
  final ChessBoard board;

  /// The key of every position so far, this one last.
  final List<int> keys;
  final List<ChessMove> legal;
  final ChessResult? result;

  bool get whiteToMove => board.white;
  bool get check => board.inCheck;

  ChessGame play(ChessMove move) {
    final next = board.copy()..make(move);
    return ChessGame._from([...moves, move], next, [...keys, next.key]);
  }

  ChessGame undo(int plies) => ChessGame.replay([
    for (final m in moves.take(moves.length - plies)) m.code,
  ]);

  List<int> encode() => [for (final m in moves) m.code];

  /// Pieces each side has lost, the best first. Pawns that became another
  /// piece are counted as pawns lost.
  List<int> lost({required bool white}) {
    final left = List.filled(7, 0);
    for (final man in board.squares) {
      if (man != 0 && man > 0 == white) left[man.abs()]++;
    }
    const full = [0, 8, 2, 2, 2, 1, 1];
    return [
      for (var kind = Man.queen; kind >= Man.pawn; kind--)
        for (var i = left[kind]; i < full[kind]; i++) kind,
    ];
  }
}
