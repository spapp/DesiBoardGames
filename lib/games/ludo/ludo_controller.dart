import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../race/dice.dart';
import '../race/race_session.dart';
import 'ludo_ai.dart';
import 'ludo_engine.dart';

final diceProvider = Provider<Dice>((ref) => FairDice());

final ludoProvider = NotifierProvider<LudoController, RaceSession?>(
  LudoController.new,
);

class LudoController extends RaceController {
  @override
  String get name => 'ludo';
  @override
  Dice get dice => ref.read(diceProvider);
  @override
  RaceState newGame(List<Seat> seats) => LudoState.start(seats);
  @override
  RaceState readGame(Map<String, dynamic> json) => LudoState.fromJson(json);
  @override
  int chooseToken(RaceState game) => chooseLudoToken(game as LudoState);
}
