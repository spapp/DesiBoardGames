import 'dart:convert';
import 'dart:math';

import 'package:desi_board_games/games/ludo/ludo_ai.dart';
import 'package:desi_board_games/games/ludo/ludo_engine.dart';
import 'package:desi_board_games/games/race/dice.dart';
import 'package:flutter_test/flutter_test.dart';

const two = [Seat.person, Seat.off, Seat.computer, Seat.off];
const four = [Seat.person, Seat.computer, Seat.computer, Seat.computer];

LudoState at(List<List<int>> tokens, {int turn = 0, int sixes = 0}) =>
    LudoState(seats: four, tokens: tokens, turn: turn, sixes: sixes);

List<List<int>> yard() => List.generate(4, (_) => List.filled(4, -1));

void main() {
  test('the track is 52 different squares, each next to the last', () {
    expect(LudoBoard.path.toSet().length, 52);
    for (var i = 0; i < 52; i++) {
      final (r1, c1) = LudoBoard.path[i];
      final (r2, c2) = LudoBoard.path[(i + 1) % 52];
      expect(max((r1 - r2).abs(), (c1 - c2).abs()), 1, reason: 'square $i');
    }
  });

  test('home paths follow on from the track', () {
    for (var p = 0; p < 4; p++) {
      final (r1, c1) = LudoBoard.position(p, 0, 50);
      final (r2, c2) = LudoBoard.position(p, 0, 51);
      expect((r1 - r2).abs() + (c1 - c2).abs(), closeTo(1, 0.001));
    }
  });

  test('only a six leaves the yard', () {
    final s = LudoState.start(two);
    expect(s.roll(5).turn, 2);
    final six = s.roll(6);
    expect(six.dice, 6);
    final out = six.move(0);
    expect(out.tokens[0][0], 0);
    expect(out.turn, 0, reason: 'a six rolls again');
  });

  test('three sixes lose the turn', () {
    final t = yard()..[0] = [5, -1, -1, -1];
    final s = at(t, sixes: 2).roll(6);
    expect(s.event, RaceEvent.threeSixes);
    expect(s.turn, 1);
    expect(s.sixes, 0);
  });

  test('landing on a rival sends it back and rolls again', () {
    final t = yard()
      ..[0] = [14, -1, -1, -1]
      ..[1] = [4, -1, -1, -1]; // green on square 17
    final s = at(t).roll(3).move(0);
    expect(s.event, RaceEvent.capture);
    expect(s.tokens[1][0], LudoBoard.yard);
    expect(s.turn, 0);
  });

  test('stars are safe', () {
    final t = yard()
      ..[0] = [18, -1, -1, -1]
      ..[1] = [8, -1, -1, -1]; // green on star 21
    final s = at(t).roll(3).move(0);
    expect(s.event, RaceEvent.none);
    expect(s.tokens[1][0], 8);
  });

  test('home needs the exact number', () {
    final t = yard()..[0] = [54, -1, -1, -1];
    expect(at(t).roll(3).turn, 1);
    final s = at(t).roll(2).move(0);
    expect(s.tokens[0][0], LudoBoard.home);
    expect(s.turn, 0);
  });

  test('saving keeps the whole game', () {
    final s = LudoState.start(four).roll(6);
    final json = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
    expect(
      jsonEncode(LudoState.fromJson(json).toJson()),
      jsonEncode(s.toJson()),
    );
  });

  test('computer games always finish with everyone placed', () {
    for (final seats in [two, four]) {
      for (var g = 0; g < 100; g++) {
        final dice = Random(g);
        var s = LudoState.start(seats);
        var steps = 0;
        while (!s.isOver) {
          expect(++steps, lessThan(20000));
          s = s.dice == null
              ? s.roll(1 + dice.nextInt(6))
              : s.move(chooseLudoToken(s));
        }
        expect(s.ranking.toSet().length, s.playing);
      }
    }
  });

  test('the dice are fair', () {
    final dice = FairDice();
    final counts = List.filled(6, 0);
    const rolls = 60000;
    for (var i = 0; i < rolls; i++) {
      counts[dice.roll() - 1]++;
    }
    // Chi-squared, 5 degrees of freedom: 30 is a one-in-70,000 fluke.
    final chi = counts.fold<double>(
      0,
      (sum, c) => sum + pow(c - rolls / 6, 2) / (rolls / 6),
    );
    expect(chi, lessThan(30));
  });
}
