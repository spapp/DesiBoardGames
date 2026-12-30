import 'dart:convert';
import 'dart:math';

import 'package:desi_board_games/games/pachisi/pachisi_ai.dart';
import 'package:desi_board_games/games/pachisi/pachisi_engine.dart';
import 'package:desi_board_games/games/race/dice.dart';
import 'package:flutter_test/flutter_test.dart';

const two = [Seat.person, Seat.off, Seat.computer, Seat.off];
const four = [Seat.person, Seat.computer, Seat.computer, Seat.computer];

List<List<int>> waiting() => List.generate(4, (_) => List.filled(4, -1));

PachisiState at(List<List<int>> tokens) => PachisiState(
  seats: four,
  tokens: tokens,
  turn: 0,
  started: List.filled(4, true),
);

void main() {
  test('the ring is 68 different squares, each next to the last', () {
    final cells = [
      for (var i = 0; i < PachisiBoard.ring; i++) PachisiBoard.ringCell(i),
    ];
    expect(cells.toSet().length, 68);
    for (var i = 0; i < 68; i++) {
      final (r1, c1) = cells[i];
      final (r2, c2) = cells[(i + 1) % 68];
      expect(max((r1 - r2).abs(), (c1 - c2).abs()), 1, reason: 'square $i');
    }
  });

  test('every walk is unbroken, for every player', () {
    for (var p = 0; p < 4; p++) {
      for (var i = 0; i < 82; i++) {
        final (r1, c1) = PachisiBoard.position(p, 0, i);
        final (r2, c2) = PachisiBoard.position(p, 0, i + 1);
        expect(max((r1 - r2).abs(), (c1 - c2).abs()), closeTo(1, 0.001));
      }
    }
  });

  test('there are twelve castles, and a 25 from the start reaches one', () {
    expect(
      [for (var i = 0; i < 68; i++) i].where(PachisiBoard.isCastle).length,
      12,
    );
    final square = PachisiBoard.square(0, PachisiBoard.waiting + 25)!;
    expect(PachisiBoard.isCastle(square), isTrue);
    expect(square % 17, 0, reason: 'the tip of the next arm');
  });

  test('the first piece enters on anything, the next needs a grace', () {
    var s = PachisiState.start(two).roll(3).move(0);
    expect(s.tokens[0][0], 2);
    expect(s.turn, 2);
    s = s.roll(2).move(0);
    expect(s.roll(4).movable(4), [0]);
    final grace = s.roll(10);
    expect(grace.movable(10), [0, 1, 2, 3]);
    expect(grace.move(1).turn, 0, reason: 'a grace throws again');
  });

  test('landing on rivals sends them all back and throws again', () {
    final t = waiting()
      ..[0] = [27, -1, -1, -1]
      ..[1] = [12, 12, -1, -1]; // ring square 22, the same as red 29
    final s = at(t).roll(2).move(0);
    expect(PachisiBoard.square(1, 12), PachisiBoard.square(0, 29));
    expect(s.event, RaceEvent.capture);
    expect(s.tokens[1], [-1, -1, -1, -1]);
    expect(s.turn, 0);
  });

  test('a rival on a castle cannot be reached', () {
    final t = waiting()
      ..[0] = [25, -1, -1, -1]
      ..[1] = [11, -1, -1, -1]; // castle, the same square as red 28
    expect(PachisiBoard.square(1, 11), PachisiBoard.square(0, 28));
    expect(at(t).movable(3), isEmpty);
    expect(at(t).movable(4), [0]);
  });

  test('home needs the exact number', () {
    final t = waiting()..[0] = [80, -1, -1, -1];
    expect(at(t).movable(4), isEmpty);
    expect(at(t).roll(3).move(0).event, RaceEvent.tokenHome);
  });

  test('from the last square, only a grace brings a piece home', () {
    final t = waiting()..[0] = [82, -1, -1, -1];
    for (final value in [2, 3, 4, 5]) {
      expect(at(t).movable(value), isEmpty);
    }
    for (final value in [6, 10, 25]) {
      expect(at(t).roll(value).move(0).tokens[0][0], PachisiBoard.home);
    }
  });

  test('saving keeps the whole game', () {
    final s = PachisiState.start(four).roll(25);
    final json = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
    expect(
      jsonEncode(PachisiState.fromJson(json).toJson()),
      jsonEncode(s.toJson()),
    );
  });

  test('computer games always finish with everyone placed', () {
    var throws = 0;
    for (final seats in [two, four]) {
      for (var g = 0; g < 100; g++) {
        final random = Random(g);
        var s = PachisiState.start(seats);
        var steps = 0;
        while (!s.isOver) {
          expect(++steps, lessThan(40000));
          if (s.dice == null) {
            throws++;
            var up = 0;
            for (var i = 0; i < 6; i++) {
              if (random.nextBool()) up++;
            }
            s = s.roll(Cowries.value(up));
          } else {
            s = s.move(choosePachisiToken(s));
          }
        }
        expect(s.ranking.toSet().length, s.playing);
      }
    }
    // ignore: avoid_print
    print('PACHISI throws per game: ${throws / 200}');
  });

  test('the cowries are fair', () {
    final cowries = Cowries();
    final counts = <int, int>{};
    const throws = 64000;
    for (var i = 0; i < throws; i++) {
      counts.update(cowries.roll(), (n) => n + 1, ifAbsent: () => 1);
    }
    const ways = {25: 1, 10: 6, 2: 15, 3: 20, 4: 15, 5: 6, 6: 1};
    var chi = 0.0;
    for (final MapEntry(key: value, value: share) in ways.entries) {
      final expected = throws * share / 64;
      chi += pow((counts[value] ?? 0) - expected, 2) / expected;
      expect(Cowries.value(Cowries.mouthsUp(value)), value);
    }
    expect(chi, lessThan(35));
  });
}
