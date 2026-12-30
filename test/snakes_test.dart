import 'dart:convert';
import 'dart:math';

import 'package:desi_board_games/games/snakes/snakes_engine.dart';
import 'package:flutter_test/flutter_test.dart';

const two = [Seat.person, Seat.off, Seat.computer, Seat.off];
const four = [Seat.person, Seat.computer, Seat.computer, Seat.computer];

SnakesState at(List<int> squares, {int turn = 0, List<Seat> seats = four}) =>
    SnakesState(
      seats: seats,
      tokens: [
        for (final s in squares) [s],
      ],
      turn: turn,
    );

void main() {
  test('squares run back and forth from the bottom left', () {
    expect(SnakesBoard.position(0, 1), (9.5, 0.5));
    expect(SnakesBoard.position(0, 10), (9.5, 9.5));
    expect(SnakesBoard.position(0, 11), (8.5, 9.5));
    expect(SnakesBoard.position(0, 20), (8.5, 0.5));
    expect(SnakesBoard.position(0, 100), (0.5, 0.5));
    for (var n = 1; n < 100; n++) {
      final (r1, c1) = SnakesBoard.position(0, n);
      final (r2, c2) = SnakesBoard.position(0, n + 1);
      expect((r1 - r2).abs() + (c1 - c2).abs(), closeTo(1, 1e-9));
    }
  });

  test('ladders go up, snakes go down, and none leads into another', () {
    SnakesBoard.ladders.forEach((foot, top) => expect(top, greaterThan(foot)));
    SnakesBoard.snakes.forEach((head, tail) => expect(tail, lessThan(head)));
    final starts = {...SnakesBoard.ladders.keys, ...SnakesBoard.snakes.keys};
    expect(starts, hasLength(15));
    expect(starts, isNot(contains(100)));
    for (final end in [
      ...SnakesBoard.ladders.values,
      ...SnakesBoard.snakes.values,
    ]) {
      expect(starts, isNot(contains(end)));
    }
  });

  test('a snake is drawn from its head square to its tail square', () {
    SnakesBoard.snakes.forEach((head, tail) {
      for (final (t, square) in [(0.0, head), (1.0, tail)]) {
        final (r, c) = SnakesBoard.body(head, t);
        final (r2, c2) = SnakesBoard.position(0, square);
        expect(r, closeTo(r2, 1e-6));
        expect(c, closeTo(c2, 1e-6));
      }
      for (var i = 0; i <= 50; i++) {
        final (r, c) = SnakesBoard.body(head, i / 50);
        expect(r, inInclusiveRange(0, 10));
        expect(c, inInclusiveRange(0, 10));
      }
    });
  });

  test('any number starts, and the turn passes', () {
    final s = SnakesState.start(two).roll(3).move(0);
    expect(s.tokens[0], [3]);
    expect(s.turn, 2);
    expect(s.event, RaceEvent.none);
  });

  test('a ladder lifts and a snake drops', () {
    final up = at([0, 0, 0, 0]).roll(4);
    expect(up.stop(0), 4);
    expect(up.move(0).tokens[0], [25]);
    expect(up.move(0).event, RaceEvent.ladder);
    final down = at([97, 0, 0, 0]).roll(2);
    expect(down.stop(0), 99);
    expect(down.move(0).tokens[0], [41]);
    expect(down.move(0).event, RaceEvent.snake);
  });

  test('a six rolls again', () {
    expect(at([10, 0, 0, 0]).roll(6).move(0).turn, 0);
    // Even when it is too big to use.
    final stuck = at([98, 0, 0, 0]).roll(6);
    expect(stuck.turn, 0);
    expect(stuck.dice, isNull);
    expect(stuck.event, RaceEvent.noMove);
  });

  test('100 needs the exact number', () {
    final over = at([98, 0, 0, 0]).roll(3);
    expect(over.tokens[0], [98]);
    expect(over.turn, 1);
    final exact = at([98, 0, 0, 0]).roll(2).move(0);
    expect(exact.ranking, [0]);
    expect(exact.event, RaceEvent.finished);
    expect(exact.isSettled, isTrue);
    expect(exact.isOver, isFalse);
  });

  test('nobody is sent back', () {
    final s = at([8, 11, 0, 0]).roll(3).move(0);
    expect(s.tokens[0], [11]);
    expect(s.tokens[1], [11]);
  });

  test('a saved game comes back the same; a broken one is refused', () {
    final s = at([88, 24, 61, 0]).roll(5);
    final back = SnakesState.fromJson(
      jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>,
    );
    expect(back.toJson(), s.toJson());
    final broken = s.toJson()
      ..['tokens'] = [
        [101],
        [1],
        [1],
        [1],
      ];
    expect(
      () => SnakesState.fromJson(
        jsonDecode(jsonEncode(broken)) as Map<String, dynamic>,
      ),
      throwsA(anything),
    );
  });

  test('500 whole games finish, and every seat wins its share', () {
    final random = Random(5);
    final wins = List.filled(4, 0);
    for (var g = 0; g < 500; g++) {
      RaceState s = SnakesState.start(four);
      var rolls = 0;
      while (!s.isOver) {
        s = s.roll(1 + random.nextInt(6));
        if (s.dice != null) s = s.move(0);
        expect(++rolls, lessThan(5000));
      }
      expect(s.ranking.toSet(), {0, 1, 2, 3});
      wins[s.ranking.first]++;
    }
    for (final w in wins) {
      expect(w, inInclusiveRange(80, 175));
    }
  });
}
