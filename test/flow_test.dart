import 'dart:convert';

import 'package:desi_board_games/app/app.dart';
import 'package:desi_board_games/app/settings.dart';
import 'package:desi_board_games/app/store.dart';
import 'package:desi_board_games/games/business/business_board.dart';
import 'package:desi_board_games/games/business/business_engine.dart';
import 'package:desi_board_games/games/business/business_session.dart';
import 'package:desi_board_games/games/carrom/carrom_engine.dart';
import 'package:desi_board_games/games/carrom/carrom_session.dart';
import 'package:desi_board_games/games/chess/chess_engine.dart';
import 'package:desi_board_games/games/chess/chess_session.dart';
import 'package:desi_board_games/games/ludo/ludo_controller.dart';
import 'package:desi_board_games/screens/intro.dart';
import 'package:desi_board_games/games/pachisi/pachisi_controller.dart';
import 'package:desi_board_games/games/race/race.dart';
import 'package:desi_board_games/games/race/race_session.dart';
import 'package:desi_board_games/games/snakes/snakes_controller.dart';
import 'package:desi_board_games/l10n/words.dart';
import 'package:desi_board_games/screens/race_play_screen.dart';
import 'package:desi_board_games/services/ads.dart';
import 'package:desi_board_games/widgets/carrom_board.dart';
import 'package:desi_board_games/widgets/chess_board.dart';
import 'package:desi_board_games/widgets/board_theme.dart';
import 'package:desi_board_games/screens/business_book_screen.dart';
import 'package:desi_board_games/widgets/petals.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Taps a square of the chess board, by its name.
Future<void> tapSquare(WidgetTester tester, String name) async {
  final box = tester.getRect(find.byType(ChessBoardView));
  final column = 'abcdefgh'.indexOf(name[0]).toDouble();
  final row = 8.0 - int.parse(name[1]);
  await tester.tapAt(box.topLeft + ChessView.spot(column, row) * box.width);
  await tester.pump();
}

void main() {
  test('every language has every word', () {
    final english = appWords['en']!;
    for (final MapEntry(key: code, value: words) in appWords.entries) {
      expect(words.keys.toSet(), english.keys.toSet(), reason: code);
      expect(words.values.every((w) => w.trim().isNotEmpty), isTrue);
      for (final rules in [
        'chessRules',
        'carromRules',
        'businessRules',
        'ludoRules',
        'pachisiRules',
        'snakesRules',
      ]) {
        expect(
          words[rules]!.split('#').length,
          english[rules]!.split('#').length,
          reason: '$code $rules',
        );
      }
    }
  });

  test('full-screen ads are at most every second match, 3 minutes apart', () {
    var now = DateTime(2026);
    final pacing = AdPacing(now: () => now);
    expect(pacing.matchFinished(), isFalse, reason: 'never the first match');
    expect(pacing.matchFinished(), isTrue);
    pacing.shown();
    now = now.add(const Duration(minutes: 1));
    expect(pacing.matchFinished(), isFalse);
    expect(pacing.matchFinished(), isFalse, reason: 'too soon');
    now = now.add(const Duration(minutes: 3));
    expect(pacing.matchFinished(), isTrue);
  });

  testWidgets('a new player picks a language and reaches home', (tester) async {
    await openApp(tester, language: null);
    await tester.tap(find.text('தமிழ்'));
    await settle(tester);
    await tester.tap(find.text(appWords['ta']!['goOn']!));
    await settle(tester);
    expect(find.text(appWords['ta']!['chessLine']!), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('the opening plays, then leaves the game room', (tester) async {
    await openApp(tester, intro: true);
    expect(find.byType(IntroOverlay), findsOneWidget);
    await settle(tester, 2200);
    expect(find.byType(IntroOverlay), findsNothing);
    expect(find.text('Chess'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('a tap skips the opening', (tester) async {
    await openApp(tester, intro: true);
    await tester.tap(find.byType(IntroOverlay));
    await settle(tester, 600);
    expect(find.byType(IntroOverlay), findsNothing);
    await closeApp(tester);
  });

  testWidgets('swipe to the next table and open its game', (tester) async {
    await openApp(tester);
    await settle(tester, 1000);
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await settle(tester, 900);
    expect(find.text('Ludo'), findsOneWidget);
    await tester.tap(find.byTooltip('Snakes & Ladders'));
    await settle(tester, 900);
    expect(find.text('Snakes & Ladders'), findsOneWidget);
    // The small pictures jump straight to any game.
    await tester.tap(find.byKey(const ValueKey('pick-chess')));
    await settle(tester, 900);
    expect(find.text('Chess'), findsOneWidget);
    await tester.tap(find.text('Play'));
    await settle(tester, 1200);
    expect(find.text('Start'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('play a pawn, the computer replies, undo, and resume', (
    tester,
  ) async {
    final app = await openApp(tester, at: '/chess');
    ChessSession session() => app.read(chessProvider)!;
    await tester.tap(find.text('Start'));
    await settle(tester, 1200);
    await tapSquare(tester, 'e2');
    expect(session().targets, {20, 28});
    await tapSquare(tester, 'e4');
    expect(session().game.moves.length, 1);
    await settle(tester, 1500);
    expect(session().game.moves.length, 2);
    // Saved as we go.
    expect(app.read(storeProvider).json('chess.game')!['moves'], hasLength(2));

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(session().game.moves, isEmpty);
    expect(session().undos, 0);

    // The second undo asks for an ad, then works.
    await tapSquare(tester, 'g1');
    await tapSquare(tester, 'f3');
    await settle(tester, 1500);
    await tester.tap(find.text('Undo'));
    await settle(tester);
    await tester.tap(find.text('Watch an ad for 3 undos'));
    await settle(tester);
    expect(session().undos, 3);
    await closeApp(tester);
  });

  testWidgets('chess: two people castle, take and finish the match', (
    tester,
  ) async {
    final ads = FakeAds();
    final app = await openApp(tester, ads: ads);
    app.read(chessProvider.notifier).begin(const ChessSetup(computer: false));
    app.read(routerProvider).go('/chess/play');
    await settle(tester, 1200);
    // Scholar's mate, after White has castled.
    for (final (from, to) in const [
      ('e2', 'e4'),
      ('e7', 'e5'),
      ('g1', 'h3'),
      ('b8', 'c6'),
      ('f1', 'c4'),
      ('a7', 'a6'),
      ('e1', 'g1'),
      ('h7', 'h6'),
      ('d1', 'h5'),
      ('g8', 'f6'),
      ('h5', 'f7'),
    ]) {
      await tapSquare(tester, from);
      await tapSquare(tester, to);
      await settle(tester, 500);
    }
    final game = app.read(chessProvider)!.game;
    expect(game.board.squares[5], Man.rook, reason: 'castled');
    expect(game.result, ChessResult.whiteWins);
    await settle(tester, 1200);
    expect(find.text('White wins'), findsOneWidget);
    expect(find.byType(Petals), findsOneWidget);
    await tester.tap(find.text('Play again'));
    await settle(tester);
    expect(ads.matches, 1);
    expect(app.read(chessProvider)!.game.moves, isEmpty);
    await closeApp(tester);
  });

  testWidgets('Business: throw, buy, build, and the computer plays', (
    tester,
  ) async {
    // Red to Ranchi; the computer to the Bus Stand; red on.
    final app = await openApp(
      tester,
      dice: SetDice([1, 2, 1, 3, 1, 1]),
      at: '/business',
    );
    BusinessSession session() => app.read(businessProvider)!;
    // The rulebook comes first; going back does not start the match.
    await tester.tap(find.text('Start'));
    await settle(tester);
    expect(find.text('Key points'), findsOneWidget);
    expect(app.read(businessProvider), isNull);
    await tester.pageBack();
    await settle(tester);
    expect(app.read(businessProvider), isNull);
    await tester.tap(find.text('Start'));
    await settle(tester);
    await tester.tap(find.byType(CheckboxListTile));
    await settle(tester);
    expect(app.read(storeProvider).flag(skipBookKey), isTrue);
    await tester.tap(find.text('Start'));
    await settle(tester);
    await tester.tap(find.text('Roll the dice'));
    await settle(tester, 2000);
    expect(session().game.phase, BusinessPhase.buy);
    await tester.tap(find.text('Buy'));
    await settle(tester, 1200);
    expect(session().game.owner[3], 0);
    expect(session().cash[0], Bank.purse - 800);
    // The other player throws and decides alone.
    await settle(tester, 5200);
    expect(session().game.place[2], 4);
    expect(session().game.turn, 0);
    // Saved as we go.
    expect(app.read(storeProvider).json('business.game')!['turn'], 0);

    await tester.tap(find.text('Build and mortgage'));
    await settle(tester);
    await tester.tap(find.text('Mortgage ₹400'));
    await settle(tester);
    expect(session().game.pledged[3], isTrue);
    expect(find.text('Redeem ₹440'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('Carrom: slide, pull back, let go; the computer answers', (
    tester,
  ) async {
    final app = await openApp(tester, at: '/carrom');
    await tester.tap(find.text('Start'));
    await settle(tester);
    CarromSession session() => app.read(carromProvider)!;
    final control = app.read(carromProvider.notifier);
    expect(session().personsTurn, isTrue);

    final groove = tester.getRect(find.byType(StrikerSlider));
    await tester.tapAt(groove.centerLeft + const Offset(60, 0));
    await tester.pump();
    expect(control.aim.value.x, lessThan(-10));
    final board = tester.getRect(find.byType(CarromBoardView));

    // A short pull is taken back.
    await tester.dragFrom(board.center, const Offset(1, 9));
    await settle(tester);
    expect(session().game.strikes, 0);
    expect(control.aim.value.power, isNull);

    // Pulled down and to the left: the striker goes up and to the right.
    final finger = await tester.startGesture(board.center);
    await finger.moveBy(const Offset(-30, 60));
    await finger.moveBy(const Offset(-10, 20));
    await tester.pump();
    expect(control.aim.value.angle, greaterThan(0.2));
    expect(control.aim.value.power, greaterThan(0.45));
    await finger.up();
    await tester.pump();
    expect(session().still, isFalse);
    // Nothing can be moved while coins are rolling.
    control.slide(5);
    expect(control.aim.value.power, isNull);
    await settle(tester, 4500);
    expect(session().game.strikes, greaterThanOrEqualTo(1));

    // The computer plays until it is the player's turn or the match is over.
    for (var i = 0; i < 60 && !session().personsTurn; i++) {
      await settle(tester, 900);
      if (session().over) break;
    }
    expect(session().personsTurn || session().over, isTrue);
    await closeApp(tester);
  });

  testWidgets('Carrom: a saved match goes on, also after leaving mid-strike', (
    tester,
  ) async {
    final saved = CarromGame(mode: CarromMode.pool);
    final app = await openApp(
      tester,
      saved: {
        'carrom.game': jsonEncode({
          'game': saved.toJson(),
          'computer': false,
          'level': 0,
        }),
      },
    );
    app.read(routerProvider).go('/carrom/play');
    await settle(tester);
    final control = app.read(carromProvider.notifier)
      ..pull(0.05, 0.9)
      ..release();
    await tester.pump(const Duration(milliseconds: 300));
    expect(app.read(carromProvider)!.still, isFalse);
    app.read(routerProvider).go('/');
    await settle(tester);
    expect(app.read(carromProvider)!.still, isTrue);
    expect(app.read(carromProvider)!.game.strikes, 1);
    expect(control.aim.value.power, isNull);
    await closeApp(tester);
  });

  testWidgets('Business: no rulebook once it is switched off', (tester) async {
    final app = await openApp(
      tester,
      at: '/business',
      saved: {skipBookKey: true},
    );
    await tester.tap(find.text('Start'));
    await settle(tester);
    expect(app.read(businessProvider), isNotNull);
    expect(find.text('Roll the dice'), findsOneWidget);
    await closeApp(tester);
  });

  testWidgets('Business: a match ends with the richest first', (tester) async {
    final ads = FakeAds();
    final app = await openApp(tester, ads: ads, dice: SetDice([4, 5]));
    app
        .read(businessProvider.notifier)
        .begin(
          const BusinessSetup(
            seats: [Seat.off, Seat.person, Seat.person, Seat.off],
          ),
        );
    final game = app.read(businessProvider)!.game
      ..turn = 2
      ..seconds = Bank.quickSeconds
      ..cash[2] = 99000;
    app.read(routerProvider).go('/business/play');
    await settle(tester);
    expect(game.turn, 2);
    await tester.tap(find.text('Roll the dice'));
    await settle(tester, 3200);
    expect(app.read(businessProvider)!.game.ranking, [2, 1]);
    expect(find.text('Game over'), findsOneWidget);
    expect(find.text('₹99,000'), findsWidgets);
    await tester.tap(find.text('Play again'));
    await settle(tester);
    expect(ads.matches, 1);
    expect(app.read(businessProvider)!.game.cash[2], Bank.purse);
    await closeApp(tester);
  });

  testWidgets('Ludo: a six brings a token out, then it walks', (tester) async {
    final app = await openApp(tester, dice: SetDice([6, 4]));
    app.read(ludoProvider.notifier).begin(const [
      Seat.person,
      Seat.off,
      Seat.person,
      Seat.off,
    ]);
    app.read(routerProvider).go('/ludo/play');
    await settle(tester);
    expect(find.text('Roll the dice'), findsOneWidget);
    await tester.tap(find.byType(DieView));
    await settle(tester, 1600);
    expect(app.read(ludoProvider)!.game.tokens[0], contains(0));
    await tester.tap(find.byType(DieView));
    await settle(tester, 2400);
    expect(app.read(ludoProvider)!.game.tokens[0], contains(4));
    expect(app.read(ludoProvider)!.game.turn, 2);
    await closeApp(tester);
  });

  testWidgets('Ludo: computers play by themselves', (tester) async {
    final app = await openApp(tester, dice: SetDice([6, 3, 1]));
    app.read(ludoProvider.notifier).begin(const [
      Seat.computer,
      Seat.off,
      Seat.person,
      Seat.off,
    ]);
    app.read(routerProvider).go('/ludo/play');
    await settle(tester, 6000);
    final s = app.read(ludoProvider)!;
    expect(s.game.turn, 2);
    expect(s.phase, RacePhase.roll);
    expect(s.game.tokens[0], contains(3));
    await closeApp(tester);
  });

  testWidgets('Pachisi: first piece enters, a 25 throws again', (tester) async {
    final app = await openApp(tester, dice: SetDice([3, 25, 2]));
    app.read(pachisiProvider.notifier).begin(const [
      Seat.person,
      Seat.off,
      Seat.person,
      Seat.off,
    ]);
    app.read(routerProvider).go('/pachisi/play');
    await settle(tester);
    expect(find.text('Throw the cowries'), findsOneWidget);
    await tester.tap(find.byType(CowriesView));
    await settle(tester, 2200);
    expect(app.read(pachisiProvider)!.game.tokens[0], contains(2));
    expect(app.read(pachisiProvider)!.game.turn, 2);
    await tester.tap(find.byType(CowriesView));
    await settle(tester, 3000);
    expect(app.read(pachisiProvider)!.game.tokens[2], contains(24));
    expect(app.read(pachisiProvider)!.bonus, isTrue);
    expect(find.textContaining('Another turn!'), findsOneWidget);
    expect(app.read(pachisiProvider)!.game.turn, 2);
    await closeApp(tester);
  });

  testWidgets('Snakes & Ladders: up a ladder, then down a snake', (
    tester,
  ) async {
    final app = await openApp(tester, dice: SetDice([4, 2]));
    app.read(snakesProvider.notifier).begin(const [
      Seat.person,
      Seat.off,
      Seat.person,
      Seat.off,
    ]);
    app.read(routerProvider).go('/snakes/play');
    await settle(tester);
    await tester.tap(find.byType(DieView));
    await settle(tester, 3200);
    // 4 is the foot of the ladder to 25.
    expect(app.read(snakesProvider)!.game.tokens[0], [25]);
    expect(app.read(snakesProvider)!.phase, RacePhase.roll);
    expect(app.read(snakesProvider)!.game.turn, 2);
    // The other player's token waits, then moves to 2.
    await tester.tap(find.byType(DieView));
    await settle(tester, 2400);
    expect(app.read(snakesProvider)!.game.tokens[2], [2]);
    // The next 2 lands on the snake at 27.
    await tester.tap(find.byType(DieView));
    await settle(tester, 1700);
    expect(find.text('Down the snake!'), findsOneWidget);
    await settle(tester, 1600);
    expect(app.read(snakesProvider)!.game.tokens[0], [5]);
    await closeApp(tester);
  });

  testWidgets('with less motion, a token moves at once', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final app = await openApp(tester, dice: SetDice([6]));
    app.read(ludoProvider.notifier).begin(const [
      Seat.person,
      Seat.off,
      Seat.person,
      Seat.off,
    ]);
    app.read(routerProvider).go('/ludo/play');
    await settle(tester);
    await tester.tap(find.byType(DieView));
    await settle(tester, 1600);
    expect(app.read(ludoProvider)!.game.tokens[0], contains(0));
    await closeApp(tester);
  });

  testWidgets('a rewarded ad opens a board; without one it stays shut', (
    tester,
  ) async {
    final ads = FakeAds(reward: false);
    final app = await openApp(tester, at: '/boards', ads: ads);
    await tester.tap(find.text('Red earth'));
    await settle(tester);
    expect(app.read(settingsProvider).board, BoardLook.stone);
    expect(find.textContaining('No ad is available'), findsOneWidget);
    ads.reward = true;
    await tester.tap(find.text('Red earth'));
    await settle(tester);
    expect(app.read(settingsProvider).board, BoardLook.earth);
    await closeApp(tester);
  });

  testWidgets('an unreadable save starts fresh instead of crashing', (
    tester,
  ) async {
    final app = await openApp(
      tester,
      saved: {
        'chess.game': '{"moves":[1,2,3]}',
        'ludo.game': 'broken',
        'pachisi.game': '{}',
        'business.game': '{"seats":[1,2]}',
        'snakes.game': '{"seats":[1,2,0,0],"tokens":[[7]],"turn":0}',
      },
    );
    expect(app.read(chessProvider), isNull);
    expect(app.read(businessProvider), isNull);
    expect(app.read(ludoProvider), isNull);
    expect(app.read(pachisiProvider), isNull);
    expect(app.read(snakesProvider), isNull);
    await closeApp(tester);
  });
}
