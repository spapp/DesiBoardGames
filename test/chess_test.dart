import 'dart:math';

import 'package:desi_board_games/games/chess/chess_ai.dart';
import 'package:desi_board_games/games/chess/chess_engine.dart';
import 'package:desi_board_games/widgets/chess_board.dart';
import 'package:flutter_test/flutter_test.dart';

/// Counts every line of play of that length. The right numbers are known, so
/// one wrong rule anywhere shows up.
int count(ChessBoard board, int depth) {
  if (depth == 0) return 1;
  var sum = 0;
  for (final m in board.reachable()) {
    if (!board.tryMake(m)) continue;
    sum += count(board, depth - 1);
    board.unmake();
  }
  return sum;
}

int at(String name) =>
    squareOf('abcdefgh'.indexOf(name[0]), int.parse(name[1]) - 1);

ChessGame playAll(String line) {
  var game = ChessGame.start();
  for (final m in line.split(' ')) {
    game = game.play(
      ChessMove.of(at(m.substring(0, 2)), at(m.substring(2, 4))),
    );
  }
  return game;
}

void main() {
  group('rules', () {
    for (final (name, fen, counts) in const [
      ('start', ChessBoard.startFen, [20, 400, 8902, 197281]),
      (
        'castling, pins and en passant',
        'r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1',
        [48, 2039, 97862],
      ),
      (
        'en passant that uncovers the king',
        '8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1',
        [14, 191, 2812, 43238],
      ),
      (
        'promotions',
        'r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1',
        [6, 264, 9467],
      ),
      (
        'promotion with check',
        'rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8',
        [44, 1486, 62379],
      ),
    ]) {
      test('every move is right: $name', () {
        final board = ChessBoard.fen(fen);
        final before = [...board.squares, board.key];
        for (final (i, n) in counts.indexed) {
          expect(count(board, i + 1), n, reason: 'depth ${i + 1}');
        }
        expect([...board.squares, board.key], before);
      });
    }

    test('the key kept move by move is the true one', () {
      final random = Random(5);
      var game = ChessGame.start();
      for (var i = 0; i < 160 && game.result == null; i++) {
        game = game.play(game.legal[random.nextInt(game.legal.length)]);
        final again = ChessGame.replay(game.encode());
        expect(again.board.key, game.board.key);
        expect(again.board.squares, game.board.squares);
      }
    });

    test('the fastest checkmate', () {
      final game = playAll('f2f3 e7e5 g2g4 d8h4');
      expect(game.result, ChessResult.blackWins);
      expect(game.check, isTrue);
    });

    test('stalemate, too few pieces, and repeats are draws', () {
      final still = ChessBoard.fen('7k/5Q2/6K1/8/8/8/8/8 b - - 0 1');
      expect(still.moves(), isEmpty);
      expect(still.inCheck, isFalse);
      for (final (fen, few) in const [
        ('8/8/4k3/8/8/3NK3/8/8 w - - 0 1', true),
        ('8/8/4k3/8/8/3RK3/8/8 w - - 0 1', false),
        ('8/8/4kb2/8/8/3BK3/8/8 w - - 0 1', false),
        ('8/8/4k3/8/8/4P3/4K3/8 w - - 0 1', false),
      ]) {
        expect(ChessBoard.fen(fen).tooFewPieces, few, reason: fen);
      }
      final again = playAll('g1f3 g8f6 f3g1 f6g8 g1f3 g8f6 f3g1 f6g8');
      expect(again.result, ChessResult.repeated);
    });

    test('taken pieces and undo', () {
      final game = playAll('e2e4 d7d5 e4d5 d8d5 b1c3');
      expect(game.lost(white: true), [Man.pawn]);
      expect(game.lost(white: false), [Man.pawn]);
      final back = game.undo(2);
      expect(back.moves.length, 3);
      expect(back.lost(white: true), isEmpty);
    });

    test('a move the rules forbid is refused', () {
      expect(
        () => ChessGame.replay([ChessMove.of(at('e2'), at('e5')).code]),
        throwsFormatException,
      );
    });
  });

  group('computer', () {
    ChessMove best(String fen, ChessLevel level) {
      final board = ChessBoard.fen(fen);
      return ChessPlayer(level, Random(1)).choose(ChessGame.at(board));
    }

    test('hard finds mate and takes a free queen', () {
      final mate = best(
        '6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1',
        ChessLevel.hard,
      );
      expect(squareName(mate.to), 'a8');
      final two = best(
        'r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4',
        ChessLevel.hard,
      );
      expect(squareName(two.to), 'f7');
      final free = best(
        'rnb1kbnr/pppp1ppp/8/4p1q1/3PP3/5N2/PPP2PPP/RNBQKB1R w KQkq - 0 1',
        ChessLevel.hard,
      );
      expect(squareName(free.to), 'g5');
    });

    test('hard answers within its time limit', () {
      final clock = Stopwatch()..start();
      chooseChessMove(
        ChessQuestion(
          moves: playAll('e2e4 e7e5 g1f3 b8c6 f1c4 g8f6').encode(),
          level: ChessLevel.hard,
          seed: 2,
        ),
      );
      expect(clock.elapsedMilliseconds, lessThan(2500));
    });

    /// Plays to the end, or stops and counts what is left.
    int match(ChessLevel white, ChessLevel black, int seed) {
      final random = Random(seed);
      final players = (ChessPlayer(white, random), ChessPlayer(black, random));
      var game = ChessGame.start();
      while (game.result == null && game.moves.length < 160) {
        final player = game.whiteToMove ? players.$1 : players.$2;
        game = game.play(player.choose(game));
      }
      final lead = ChessPlayer.evaluate(game.board);
      return switch (game.result) {
        ChessResult.whiteWins => 1,
        ChessResult.blackWins => -1,
        null => (game.whiteToMove ? lead : -lead).sign,
        _ => 0,
      };
    }

    test('medium beats easy', () {
      var score = 0;
      for (var i = 0; i < 4; i++) {
        score += match(ChessLevel.medium, ChessLevel.easy, i);
        score -= match(ChessLevel.easy, ChessLevel.medium, i + 10);
      }
      // ignore: avoid_print
      print('CHESS medium v easy: $score of 8');
      expect(score, greaterThanOrEqualTo(4));
    });
  });

  test('a tap finds the square it was drawn on', () {
    for (var c = 0; c < 8; c++) {
      for (var r = 0; r < 8; r++) {
        for (final (dc, dr) in const [(0.0, 0.0), (0.4, 0.4), (-0.4, -0.4)]) {
          expect(ChessView.square(ChessView.spot(c + dc, r + dr)), (c, r));
        }
      }
    }
    expect(ChessView.square(const Offset(0.005, 0.4)), isNull);
  });
}
