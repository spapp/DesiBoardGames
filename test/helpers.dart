import 'dart:convert';

import 'package:desi_board_games/app/app.dart';
import 'package:desi_board_games/app/store.dart';
import 'package:desi_board_games/games/carrom/carrom_ai.dart';
import 'package:desi_board_games/games/carrom/carrom_session.dart';
import 'package:desi_board_games/games/chess/chess_ai.dart';
import 'package:desi_board_games/games/chess/chess_session.dart';
import 'package:desi_board_games/games/ludo/ludo_controller.dart';
import 'package:desi_board_games/games/pachisi/pachisi_controller.dart';
import 'package:desi_board_games/games/race/dice.dart';
import 'package:desi_board_games/services/ads.dart';
import 'package:desi_board_games/screens/intro.dart';
import 'package:desi_board_games/services/feel.dart';
import 'package:desi_board_games/widgets/scene_art.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SilentFeel implements Feel {
  @override
  void play(Sound sound, {double volume = 1}) {}
}

class FakeAds implements Ads {
  FakeAds({this.reward = true});

  bool reward;
  int matches = 0;

  @override
  Future<void> start() async {}
  @override
  Future<void> afterMatch() async => matches++;
  @override
  Future<bool> watchForReward() async => reward;
}

class NoIntro extends Intro {
  @override
  bool build() => false;
}

/// Rolls the given numbers in turn, then twos.
class SetDice implements Dice {
  SetDice([this.rolls = const []]);

  final List<int> rolls;
  int _next = 0;

  @override
  int roll() => _next < rolls.length ? rolls[_next++] : 2;
}

/// Loads the real fonts, so screenshots look like the app.
Future<void> loadFonts() async {
  final manifest = jsonDecode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<dynamic>;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font
        in (family['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

Future<ProviderContainer> openApp(
  WidgetTester tester, {
  String? language = 'en',
  String? at,
  Size size = const Size(390, 844),
  Map<String, Object> saved = const {},
  FakeAds? ads,
  Dice? dice,
  bool intro = false,
  int wait = 700,
}) async {
  tester.view
    ..devicePixelRatio = 2
    ..physicalSize = size * 2;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'language': ?language, ...saved});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      storeProvider.overrideWithValue(Store(prefs)),
      feelProvider.overrideWithValue(SilentFeel()),
      if (!intro) introProvider.overrideWith(NoIntro.new),
      adsProvider.overrideWithValue(ads ?? FakeAds()),
      diceProvider.overrideWithValue(dice ?? SetDice()),
      cowriesProvider.overrideWithValue(dice ?? SetDice()),
      carromBrainProvider.overrideWithValue(
        (q) async => chooseStrike(
          CarromQuestion(game: q.game, level: CarromLevel.easy, seed: 1),
        ),
      ),
      chessBrainProvider.overrideWithValue(
        (q) async => chooseChessMove(
          ChessQuestion(moves: q.moves, level: ChessLevel.easy, seed: 1),
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  // Pictures load outside the test's own clock.
  await tester.runAsync(() async {
    await container.read(sceneSpritesProvider.future);
    for (final file in SceneFiles.all) {
      await loadPicture(file);
    }
  });
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const DesiBoardGamesApp(),
    ),
  );
  if (at != null) container.read(routerProvider).go(at);
  await settle(tester, wait);
  return container;
}

/// Lets transitions finish without waiting for endless animations.
Future<void> settle(WidgetTester tester, [int ms = 700]) async {
  await tester.pump();
  for (var t = 0; t < ms; t += 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Takes the app away and lets its last timers run out.
Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
}
