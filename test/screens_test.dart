@Tags(['shots'])
library;

import 'dart:convert';
import 'dart:math';

import 'package:desi_board_games/app/app.dart';
import 'package:desi_board_games/games/business/business_engine.dart';
import 'package:desi_board_games/games/business/business_session.dart';
import 'package:desi_board_games/games/carrom/carrom_engine.dart';
import 'package:desi_board_games/games/carrom/carrom_physics.dart';
import 'package:desi_board_games/games/carrom/carrom_session.dart';
import 'package:desi_board_games/games/chess/chess_engine.dart';
import 'package:desi_board_games/games/chess/chess_session.dart';
import 'package:desi_board_games/games/ludo/ludo_controller.dart';
import 'package:desi_board_games/games/ludo/ludo_engine.dart';
import 'package:desi_board_games/games/pachisi/pachisi_engine.dart';
import 'package:desi_board_games/games/snakes/snakes_engine.dart';
import 'package:desi_board_games/widgets/business_board.dart';
import 'package:desi_board_games/widgets/carrom_board.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const paths = {
  'home': '/',
  'chess-setup': '/chess',
  'carrom-setup': '/carrom',
  'carrom-rules': '/carrom/rules',
  'chess-rules': '/chess/rules',
  'business-setup': '/business',
  'business-rules': '/business/rules',
  'business-book': '/business/book',
  'ludo-setup': '/ludo',
  'ludo-rules': '/ludo/rules',
  'pachisi-setup': '/pachisi',
  'pachisi-rules': '/pachisi/rules',
  'snakes-setup': '/snakes',
  'snakes-rules': '/snakes/rules',
  'boards': '/boards',
  'settings': '/settings',
};

final ludoGame = LudoState(
  seats: const [Seat.person, Seat.computer, Seat.computer, Seat.computer],
  tokens: const [
    [-1, 18, 18, 4],
    [-1, 10, 56, 53],
    [-1, -1, 21, 17],
    [-1, 33, 40, 8],
  ],
  turn: 0,
  dice: 5,
);

const pachisiGame = PachisiState(
  seats: [Seat.person, Seat.computer, Seat.computer, Seat.computer],
  tokens: [
    [-1, 30, 24, 80],
    [-1, 11, 83, 5],
    [-1, -1, 33, 62],
    [-1, 20, 79, 46],
  ],
  turn: 0,
  started: [true, true, true, true],
  dice: 3,
);

const snakesGame = SnakesState(
  seats: [Seat.person, Seat.computer, Seat.computer, Seat.computer],
  tokens: [
    [88],
    [24],
    [61],
    [0],
  ],
  turn: 0,
);

/// A quiet Italian game with a trade, a castled king and Black to answer.
const chessLine =
    'e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 d2d3 f8c5 e1g1 d7d6 c2c3 c8g4 '
    'h2h3 g4f3 d1f3 e8g8';

List<int> chessCodes(String line) {
  int at(String s) => squareOf('abcdefgh'.indexOf(s[0]), int.parse(s[1]) - 1);
  return [
    for (final m in line.split(' ').where((m) => m.isNotEmpty))
      ChessMove.of(at(m.substring(0, 2)), at(m.substring(2))).code,
  ];
}

String chessSaved(String line, {bool computer = true, bool white = true}) =>
    jsonEncode({
      'computer': computer,
      'white': white,
      'level': 1,
      'moves': chessCodes(line),
      'undos': 1,
    });

/// A match well under way, with every kind of thing on the board.
BusinessGame businessGame() {
  final g = BusinessGame.start(const [
    Seat.person,
    Seat.computer,
    Seat.computer,
    Seat.computer,
  ], random: Random(2));
  for (final (p, squares) in const [
    (0, [1, 3, 5, 8, 33, 13]),
    (1, [10, 11, 12, 4, 30]),
    (2, [14, 16, 19, 20, 23]),
    (3, [24, 25, 28, 29, 31, 6]),
  ]) {
    for (final s in squares) {
      g.owner[s] = p;
    }
  }
  for (final (s, n) in const [
    (1, 3), (3, 2), (5, 1), (8, 1), (10, 4), (11, 3), //
    (14, 2), (16, 2), (19, 1), (24, 4), (25, 4), (28, 3), (29, 2),
  ]) {
    g.built[s] = n;
  }
  g.pledged[13] = true;
  for (final (p, cash, place) in const [
    (0, 6450, 8), (1, 12300, 9), (2, 880, 22), (3, 104500, 9), //
  ]) {
    g
      ..cash[p] = cash
      ..place[p] = place;
  }
  return g..seconds = 700;
}

Future<void> shoot(WidgetTester tester, String name) =>
    expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));

void main() {
  setUpAll(loadFonts);

  // Overflowing text fails these tests, so every screen is opened in every
  // language, on a normal phone and on a very small one.
  for (final code in ['en', 'hi', 'ta', 'te', 'kn']) {
    for (final small in [false, true]) {
      final size = small ? const Size(320, 568) : const Size(390, 844);
      final suffix = small ? '-small' : '';

      testWidgets('$code$suffix screens', (tester) async {
        final app = await openApp(tester, language: code, size: size);
        for (final MapEntry(key: name, value: path) in paths.entries) {
          app.read(routerProvider).go(path);
          await settle(tester);
          await shoot(tester, '$code-$name$suffix');
        }
        await closeApp(tester);
      });

      testWidgets('$code$suffix games', (tester) async {
        final app = await openApp(
          tester,
          language: code,
          size: size,
          saved: {
            'chess.game': chessSaved(chessLine),
            'business.game': jsonEncode(businessGame().toJson()),
            'ludo.game': jsonEncode(ludoGame.toJson()),
            'pachisi.game': jsonEncode(pachisiGame.toJson()),
            'snakes.game': jsonEncode(snakesGame.toJson()),
          },
        );
        app.read(routerProvider).go('/chess/play');
        await settle(tester);
        app.read(chessProvider.notifier).tap(26);
        await settle(tester);
        await shoot(tester, '$code-chess$suffix');
        final business = app.read(businessProvider.notifier);
        app.read(routerProvider).go('/business/play');
        await settle(tester);
        await shoot(tester, '$code-business$suffix');
        // Every decision has to fit too.
        for (final (name, change) in <(String, void Function(BusinessGame))>[
          (
            'buy',
            (g) => g
              ..place[0] = 35
              ..phase = BusinessPhase.buy,
          ),
          (
            'card',
            (g) => g
              ..phase = BusinessPhase.card
              ..place[0] = 2
              ..nextChest = g.chest.indexOf(8),
          ),
          (
            'luck',
            (g) => g
              ..phase = BusinessPhase.card
              ..place[0] = 15
              ..nextCard = g.deck.indexOf(17),
          ),
          (
            'debt',
            (g) => g
              ..phase = BusinessPhase.debt
              ..debt = 12600
              ..debtTo = 1,
          ),
          (
            'locked',
            (g) => g
              ..locked[0] = 1
              ..passes[0] = 1,
          ),
        ]) {
          final g = businessGame();
          change(g);
          business.show(g);
          await settle(tester);
          await shoot(tester, '$code-business-$name$suffix');
        }
        app.read(routerProvider).go('/ludo/play');
        await settle(tester);
        await shoot(tester, '$code-ludo$suffix');
        app.read(routerProvider).go('/pachisi/play');
        await settle(tester);
        await shoot(tester, '$code-pachisi$suffix');
        app.read(routerProvider).go('/snakes/play');
        await settle(tester);
        await shoot(tester, '$code-snakes$suffix');
        await closeApp(tester);
      });
    }
  }

  testWidgets('home tables', (tester) async {
    for (final (code, size, suffix) in const [
      ('en', Size(390, 844), ''),
      ('ta', Size(320, 568), '-small'),
      ('en', Size(844, 390), '-wide'),
    ]) {
      await openApp(
        tester,
        language: code,
        size: size,
        saved: {'ludo.game': jsonEncode(ludoGame.toJson())},
      );
      await settle(tester, 1200);
      for (final name in [
        'chess',
        'ludo',
        'snakes',
        'carrom',
        'business',
        'pachisi',
      ]) {
        await shoot(tester, '$code-home-$name$suffix');
        if (name == 'pachisi') break;
        await tester.tap(find.byIcon(Icons.chevron_right_rounded));
        if (name == 'chess') {
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 240));
          await shoot(tester, '$code-home-turning$suffix');
        }
        await settle(tester, 900);
      }
      await closeApp(tester);
    }
  });

  testWidgets('opening', (tester) async {
    await openApp(tester, intro: true, wait: 0);
    await shoot(tester, 'intro-0');
    for (final (i, ms) in [350, 350, 400, 500].indexed) {
      await tester.pump(Duration(milliseconds: ms));
      await shoot(tester, 'intro-${i + 1}');
    }
    await settle(tester, 1500);
    await closeApp(tester);
  });

  testWidgets('first launch', (tester) async {
    await openApp(tester, language: null);
    await shoot(tester, 'first-launch');
    await closeApp(tester);
  });

  testWidgets('chess moments', (tester) async {
    final app = await openApp(
      tester,
      saved: {'chess.game': chessSaved('f2f3 e7e5 g2g4', computer: false)},
    );
    final chess = app.read(chessProvider.notifier);
    app.read(routerProvider).go('/chess/play');
    await settle(tester);
    // The queen's long way to h4, in the middle of the glide.
    chess
      ..tap(59)
      ..tap(31);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 210));
    await shoot(tester, 'en-chess-moving');
    await settle(tester, 2000);
    expect(find.text('Black wins'), findsOneWidget);
    await shoot(tester, 'en-chess-mate');

    // A pawn walks to the end and chooses.
    chess.begin(const ChessSetup(computer: false));
    for (final code in chessCodes('a2a4 b7b5 a4b5 a7a6 b5a6 g8f6 a6a7 f6g8')) {
      chess
        ..tap(ChessMove(code).from)
        ..tap(ChessMove(code).to);
    }
    chess
      ..tap(48)
      ..tap(57);
    await settle(tester);
    expect(find.text('Your pawn becomes'), findsOneWidget);
    await shoot(tester, 'en-chess-promotion');
    await tester.tap(find.byKey(const ValueKey('promote-5')));
    await settle(tester);
    expect(app.read(chessProvider)!.game.board.squares[57], Man.queen);
    await closeApp(tester);
  });

  testWidgets('business moments', (tester) async {
    final app = await openApp(
      tester,
      dice: SetDice([1, 2]),
      saved: {'business.game': jsonEncode(businessGame().toJson())},
    );
    app.read(routerProvider).go('/business/play');
    await settle(tester);
    await tester.tap(find.text('Roll the dice'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 380));
    await shoot(tester, 'en-business-rolling');
    // Three squares on is Indore, with three houses of the elephant.
    await settle(tester, 1500);
    await shoot(tester, 'en-business-bill');
    await tester.tap(find.byKey(const ValueKey('pay-rent')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 340));
    await shoot(tester, 'en-business-paying');
    await closeApp(tester);

    for (final code in ['ta', 'te', 'hi', 'kn']) {
      final small = await openApp(
        tester,
        language: code,
        size: const Size(320, 568),
        dice: SetDice([1, 2]),
        saved: {'business.game': jsonEncode(businessGame().toJson())},
      );
      small.read(routerProvider).go('/business/play');
      await settle(tester);
      small.read(businessProvider.notifier).roll();
      await settle(tester, 1500);
      await settle(tester, 300);
      await shoot(tester, '$code-business-bill-small');
      await closeApp(tester);
    }

    final deeds = await openApp(
      tester,
      saved: {'business.game': jsonEncode(businessGame().toJson())},
    );
    deeds.read(routerProvider).go('/business/play');
    await settle(tester);
    final board = tester.getRect(find.byType(BusinessBoardView));
    await tester.tapAt(
      board.topLeft +
          BusinessView.spot(BusinessView.within(11, 0, 0)) * board.width,
    );
    await settle(tester);
    await shoot(tester, 'en-business-deed');
    await closeApp(tester);

    final again = await openApp(
      tester,
      saved: {'business.game': jsonEncode(businessGame().toJson())},
    );
    again.read(routerProvider).go('/business/play');
    await settle(tester);
    await tester.tap(find.text('Build and mortgage'));
    await settle(tester);
    await shoot(tester, 'en-business-properties');
    await closeApp(tester);

    final over = await openApp(tester);
    final g = businessGame()..finish();
    over.read(businessProvider.notifier).show(g);
    over.read(routerProvider).go('/business/play');
    await settle(tester);
    await shoot(tester, 'en-business-result');
    await closeApp(tester);
  });

  testWidgets('carrom moments', (tester) async {
    CarromGame middle([CarromMode mode = CarromMode.classic]) {
      final g = CarromGame(mode: mode)
        ..strike(const Shot(side: 0, x: 4, angle: -0.17, power: 0.95));
      if (g.turn == 1) {
        g.strike(const Shot(side: 1, x: -7, angle: 0.3, power: 0.8));
      }
      return g
        ..turn = 0
        ..points.setAll(0, [50, 30])
        ..event = CarromEvent.none;
    }

    String saved(CarromGame g, {bool computer = true}) =>
        jsonEncode({'game': g.toJson(), 'computer': computer, 'level': 1});
    for (final (code, size, suffix) in const [
      ('en', Size(390, 763), ''),
      ('en', Size(320, 568), '-small'),
      ('ta', Size(320, 568), '-small'),
      ('te', Size(360, 712), ''),
      ('en', Size(768, 1024), '-tablet'),
    ]) {
      final app = await openApp(
        tester,
        language: code,
        size: size,
        saved: {'carrom.game': saved(CarromGame(mode: CarromMode.classic))},
      );
      app.read(routerProvider).go('/carrom/play');
      await settle(tester);
      await shoot(tester, '$code-carrom-start$suffix');
      final board = tester.getRect(find.byType(CarromBoardView));
      final finger = await tester.startGesture(board.center);
      await finger.moveBy(Offset(-board.width * 0.02, board.width * 0.1));
      await finger.moveBy(Offset(-board.width * 0.01, board.width * 0.1));
      await tester.pump();
      await shoot(tester, '$code-carrom-aim$suffix');
      await finger.up();
      await tester.pump();
      for (var i = 0; i < 22; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await shoot(tester, '$code-carrom-break$suffix');
      await settle(tester, 1900);
      final game = middle()
        ..queenOf = 0
        ..covered = true
        ..event = CarromEvent.covered;
      game.layout.gone[Piece.queen] = true;
      app.read(carromProvider.notifier).show(game);
      await settle(tester);
      await shoot(tester, '$code-carrom$suffix');
      final end = game.copy()
        ..winner = 0
        ..event = CarromEvent.over;
      end.points[0] = 8;
      app.read(carromProvider.notifier).show(end);
      await settle(tester);
      await shoot(tester, '$code-carrom-won$suffix');
      await closeApp(tester);
    }

    final points = await openApp(
      tester,
      saved: {'carrom.game': saved(middle(CarromMode.points), computer: false)},
    );
    points.read(routerProvider).go('/carrom/play');
    await settle(tester);
    await shoot(tester, 'en-carrom-points');
    await closeApp(tester);
  });

  // Sizes of common phones, less the bars at the top and the bottom.
  testWidgets('boards on common phones', (tester) async {
    for (final (name, size) in const [
      ('android', Size(360, 712)),
      ('iphone-plus', Size(428, 845)),
    ]) {
      final app = await openApp(
        tester,
        size: size,
        saved: {
          'chess.game': chessSaved(''),
          'business.game': jsonEncode(businessGame().toJson()),
        },
      );
      app.read(routerProvider).go('/chess/play');
      await settle(tester);
      await shoot(tester, '$name-chess');
      app.read(routerProvider).go('/business/play');
      await settle(tester);
      await shoot(tester, '$name-business');
      final g = businessGame()
        ..place[0] = 35
        ..phase = BusinessPhase.buy;
      app.read(businessProvider.notifier).show(g);
      await settle(tester);
      await shoot(tester, '$name-business-buy');
      await closeApp(tester);
    }
  });

  testWidgets('chess from the black side', (tester) async {
    final app = await openApp(
      tester,
      saved: {'chess.game': chessSaved('e2e4 e7e5 g1f3', white: false)},
    );
    app.read(routerProvider).go('/chess/play');
    await settle(tester);
    app.read(chessProvider.notifier).tap(57);
    await settle(tester);
    await shoot(tester, 'en-chess-black');
    await closeApp(tester);
  });

  testWidgets('Ludo result', (tester) async {
    final app = await openApp(
      tester,
      dice: SetDice([1]),
      saved: {
        'ludo.game': jsonEncode(
          const LudoState(
            seats: [Seat.person, Seat.off, Seat.computer, Seat.off],
            tokens: [
              [56, 56, 56, 55],
              [-1, -1, -1, -1],
              [-1, 21, 4, 56],
              [-1, -1, -1, -1],
            ],
            turn: 0,
          ).toJson(),
        ),
      },
    );
    app.read(routerProvider).go('/ludo/play');
    await settle(tester);
    app.read(ludoProvider.notifier).roll();
    await settle(tester, 2600);
    expect(find.text('You win!'), findsOneWidget);
    await shoot(tester, 'en-ludo-result');
    await closeApp(tester);
  });

  testWidgets('tablet', (tester) async {
    final app = await openApp(
      tester,
      size: const Size(820, 1180),
      saved: {'ludo.game': jsonEncode(ludoGame.toJson())},
    );
    await shoot(tester, 'tablet-home');
    app.read(routerProvider).go('/ludo/play');
    await settle(tester);
    expect(app.read(ludoProvider)!.movable, isNotEmpty);
    await shoot(tester, 'tablet-ludo');
    app.read(chessProvider.notifier).begin(const ChessSetup());
    app.read(routerProvider).go('/chess/play');
    await settle(tester, 1200);
    await shoot(tester, 'tablet-chess');
    app.read(businessProvider.notifier).show(businessGame());
    app.read(routerProvider).go('/business/play');
    await settle(tester);
    await shoot(tester, 'tablet-business');
    await closeApp(tester);
  });
}
