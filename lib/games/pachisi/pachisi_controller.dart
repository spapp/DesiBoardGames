import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../race/dice.dart';
import '../race/race_session.dart';
import 'pachisi_ai.dart';
import 'pachisi_engine.dart';

final cowriesProvider = Provider<Dice>((ref) => Cowries());

final pachisiProvider = NotifierProvider<PachisiController, RaceSession?>(
  PachisiController.new,
);

class PachisiController extends RaceController {
  @override
  String get name => 'pachisi';
  @override
  Dice get dice => ref.read(cowriesProvider);
  @override
  RaceState newGame(List<Seat> seats) => PachisiState.start(seats);
  @override
  RaceState readGame(Map<String, dynamic> json) => PachisiState.fromJson(json);
  @override
  int chooseToken(RaceState game) => choosePachisiToken(game as PachisiState);
}
