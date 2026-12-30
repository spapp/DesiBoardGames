import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ludo/ludo_controller.dart' show diceProvider;
import '../race/dice.dart';
import '../race/race_session.dart';
import 'snakes_engine.dart';

final snakesProvider = NotifierProvider<SnakesController, RaceSession?>(
  SnakesController.new,
);

class SnakesController extends RaceController {
  @override
  String get name => 'snakes';
  @override
  Dice get dice => ref.read(diceProvider);
  @override
  RaceState newGame(List<Seat> seats) => SnakesState.start(seats);
  @override
  RaceState readGame(Map<String, dynamic> json) => SnakesState.fromJson(json);

  /// One token each, so the computer has nothing to choose.
  @override
  int chooseToken(RaceState game) => 0;
}
