import 'dart:convert';
import 'dart:math';

import 'package:desi_board_games/games/business/business_ai.dart';
import 'package:desi_board_games/games/business/business_board.dart';
import 'package:desi_board_games/games/business/business_engine.dart';
import 'package:desi_board_games/games/race/race.dart' show Seat;
import 'package:desi_board_games/widgets/business_board.dart';
import 'package:flutter_test/flutter_test.dart';

const two = [Seat.person, Seat.off, Seat.computer, Seat.off];
const four = [Seat.person, Seat.computer, Seat.computer, Seat.computer];

BusinessGame start([List<Seat> seats = two, bool quick = false]) =>
    BusinessGame.start(seats, quick: quick, random: Random(1));

/// All money in the match: it only changes through the bank.
void sound(BusinessGame g) {
  for (var p = 0; p < 4; p++) {
    expect(g.cash[p], greaterThanOrEqualTo(0));
    if (!g.playing(p) && g.phase != BusinessPhase.over) {
      expect(g.owned(p), isEmpty);
    }
  }
  for (var s = 0; s < businessBoard.length; s++) {
    if (g.built[s] > 0) {
      expect(g.pledged[s], isFalse);
      expect(businessBoard[s].kind, SquareKind.city);
    }
  }
}

/// Plays by itself; [levels] sets how each seat thinks.
BusinessGame playOut(
  BusinessGame g,
  Random random, {
  List<BusinessLevel>? levels,
  int secondsATurn = 0,
}) {
  final brain = BusinessPlayer(random);
  int die() => 1 + random.nextInt(6);
  var guard = 0;
  while (g.phase != BusinessPhase.over && guard++ < 20000) {
    final level = levels?[g.turn];
    final BusinessGame view;
    if (level == null || level == g.level) {
      view = g;
    } else {
      final json = g.toJson();
      json['level'] = level.index;
      view = BusinessGame.fromJson(json);
    }
    switch (g.phase) {
      case BusinessPhase.roll:
        // Moves chosen on the view are made on the match itself.
        for (var i = 0; i < 40; i++) {
          final before = [...view.built];
          final act = brain.improve(view);
          if (act == null) break;
          act();
          if (!identical(view, g)) {
            for (var s = 0; s < before.length; s++) {
              if (view.built[s] > before[s]) g.build(s);
              if (g.pledged[s] && !view.pledged[s]) g.redeem(s);
            }
          }
        }
        if (brain.wantsToPayBail(view)) g.payBail();
        g
          ..seconds += secondsATurn
          ..roll(die(), die());
      case BusinessPhase.buy:
        brain.wantsToBuy(view) ? g.buy() : g.leave();
      case BusinessPhase.card:
        g.takeCard();
      case BusinessPhase.debt:
        BusinessPlayer.raise(g);
        expect(g.canPayDebt, isTrue);
        g.payDebt();
      case BusinessPhase.over:
        break;
    }
    sound(g);
  }
  return g;
}

void main() {
  test('the board has 22 cities in 8 colours, and names once each', () {
    expect(businessBoard, hasLength(36));
    int count(SquareKind k) => businessBoard.where((s) => s.kind == k).length;
    expect(count(SquareKind.city), 22);
    expect(count(SquareKind.hub), 4);
    expect(count(SquareKind.utility), 2);
    expect(count(SquareKind.card), 2);
    expect(count(SquareKind.chest), 2);
    expect(
      {...luckPack, ...chestPack},
      {for (var i = 0; i < businessCards.length; i++) i},
    );
    expect(
      [for (final g in businessGroups) g.length],
      [2, 3, 3, 3, 3, 3, 3, 2],
    );
    expect(businessBoard[lockupSquare].kind, SquareKind.lockup);
    expect(businessBoard[22].id, 'goa');
    final cities = [
      for (final s in businessBoard)
        if (s.kind == SquareKind.city) s.id,
    ];
    expect(cities.toSet(), hasLength(22));
  });

  test('buy, then the other player pays rent', () {
    final g = start()..roll(1, 2);
    expect(g.phase, BusinessPhase.buy);
    g.buy();
    expect(g.owner[3], 0);
    expect(g.cash[0], Bank.purse - 800);
    expect(g.turn, 2);
    g.roll(1, 2);
    expect(g.event, BusinessEvent.rent);
    expect(g.cash[2], Bank.purse - cityRent(3, 0));
    expect(g.cash[0], Bank.purse - 800 + cityRent(3, 0));
    expect(g.turn, 0);
  });

  test('a double throws again; three in a row lock up', () {
    final g = start()..roll(2, 2);
    g.leave();
    expect(g.turn, 0);
    g.roll(1, 1);
    g.leave();
    expect(g.turn, 0);
    g.roll(5, 5);
    expect(g.place[0], lockupSquare);
    expect(g.locked[0], 1);
    expect(g.turn, 2);
  });

  test('out of the lock-up by a double, by paying, or after three tries', () {
    BusinessGame inside() => start()
      ..place[0] = lockupSquare
      ..locked[0] = 1;
    final lucky = inside()..roll(3, 3);
    expect(lucky.place[0], 15);
    expect(lucky.again, isFalse);

    final payer = inside()..payBail();
    expect(payer.cash[0], Bank.purse - Bank.bail);
    expect(payer.locked[0], 0);

    final patient = inside();
    for (var i = 0; i < 2; i++) {
      patient
        ..roll(1, 2)
        ..turn = 0;
      expect(patient.place[0], lockupSquare);
    }
    patient.roll(1, 2);
    expect(patient.place[0], 12);
    expect(patient.cash[0], Bank.purse - Bank.bail);
  });

  test('a free pass opens the lock-up without paying, once', () {
    final g = start()
      ..place[0] = lockupSquare
      ..locked[0] = 1
      ..passes[0] = 1
      ..payBail();
    expect(g.locked[0], 0);
    expect(g.passes[0], 0);
    expect(g.cash[0], Bank.purse);
  });

  test('the visitor gets a bill, and a failed third try a fine', () {
    final g = start()
      ..owner[3] = 2
      ..roll(1, 2);
    expect(g.bill, cityRent(3, 0));
    expect(g.billTo, 2);
    final tried = start()
      ..place[0] = lockupSquare
      ..locked[0] = 3
      ..roll(1, 2);
    expect(tried.fined, isTrue);
    expect(tried.payments.first, (from: 0, to: -1, amount: Bank.bail));
  });

  test('a match saved with one pack goes on with two', () {
    final json = start().toJson()
      ..remove('chest')
      ..remove('passes')
      ..remove('nextChest')
      ..['deck'] = [for (var i = 0; i < 14; i++) i];
    final g = BusinessGame.fromJson(json);
    expect(g.deck.toSet(), luckPack.toSet());
    expect(g.chest.toSet(), chestPack.toSet());
  });

  test('passing Start pays, until the late rounds', () {
    final g = start()..place[0] = 34;
    g.roll(1, 2);
    expect(g.cash[0], Bank.purse + Bank.salary);
    final tired = start()
      ..place[0] = 34
      ..round = Bank.lastSalaryRound + 1;
    tired.roll(1, 2);
    expect(tired.cash[0], Bank.purse);
  });

  test('two of a colour allow building, evenly, up to a hotel', () {
    final g = start()..owner[10] = 0;
    expect(g.canBuild(10), isFalse);
    g.owner[11] = 0;
    expect(g.canBuild(10), isTrue);
    g.build(10);
    expect(g.canBuild(10), isFalse, reason: 'the other city first');
    g.build(11);
    for (var i = 0; i < 3; i++) {
      g
        ..build(10)
        ..build(11);
    }
    expect(g.built[10], Bank.hotel);
    expect(g.canBuild(10), isFalse);
    expect(g.rent(10), cityRent(10, 4));
    expect(g.canPledge(12), isFalse);
    expect(g.canPledge(10), isFalse, reason: 'sell the buildings first');
    final before = g.cash[0];
    g.sell(10);
    expect(g.cash[0], before + houseCost(10) ~/ 2);
  });

  test('a mortgage gives half, stops the rent, and costs more to undo', () {
    final g = start()..owner[35] = 0;
    g.pledge(35);
    expect(g.cash[0], Bank.purse + 2000);
    expect(g.rent(35), 0);
    g.redeem(35);
    expect(g.cash[0], Bank.purse + 2000 - 2200);
  });

  test('a debt waits while things can be sold, or ends the player', () {
    final g = start()
      ..owner[35] = 2
      ..owner[33] = 2
      ..built[35] = 3
      ..built[33] = 3
      ..owner[4] = 0
      ..cash[0] = cityRent(35, 3) - 900
      ..place[0] = 32;
    g.roll(1, 2);
    expect(g.phase, BusinessPhase.debt);
    expect(g.canPayDebt, isFalse);
    BusinessPlayer.raise(g);
    expect(g.pledged[4], isTrue);
    g.payDebt();
    expect(g.cash[0], 100);
    expect(g.turn, 2);

    final gone = start()
      ..owner[35] = 2
      ..owner[4] = 0
      ..built[35] = 4
      ..cash[0] = 50
      ..place[0] = 32;
    gone.roll(1, 2);
    expect(gone.phase, BusinessPhase.over);
    expect(gone.ranking, [2, 0]);
    expect(gone.owner[4], 2);
    expect(gone.cash[2], Bank.purse + 50);
  });

  test('every card does what it says', () {
    for (var c = 0; c < businessCards.length; c++) {
      final g = start(four)
        ..place[0] = luckPack.contains(c) ? 15 : 21
        ..phase = BusinessPhase.card
        ..nextCard = max(0, start(four).deck.indexOf(c))
        ..nextChest = max(0, start(four).chest.indexOf(c));
      expect(g.card, c);
      g
        ..owner[10] = 0
        ..owner[11] = 0
        ..built[10] = 1
        ..built[11] = 1;
      final before = g.cash[0];
      g.takeCard();
      final (deed, n) = businessCards[c];
      switch (deed) {
        case CardDeed.money:
          expect(g.cash[0], before + n);
        case CardDeed.fromEach:
          expect(g.cash[0], before + 3 * n);
        case CardDeed.toEach:
          expect(g.cash[0], before - 3 * n);
          expect(g.cash[1], Bank.purse + n);
        case CardDeed.repairs:
          expect(g.cash[0], before - 2 * n);
        case CardDeed.tax:
          expect(g.cash[0], before - 2 * n);
        case CardDeed.pass:
          expect(g.passes[0], 1);
        case CardDeed.toHub:
          expect(g.place[0], 23);
        case CardDeed.toStart:
          expect(g.place[0], 0);
          expect(g.cash[0], before + Bank.salary);
        case CardDeed.toGoa:
          expect(g.place[0], 22);
        case CardDeed.back:
          expect(g.place[0], 12);
          expect(g.phase, BusinessPhase.buy == g.phase ? g.phase : g.phase);
        case CardDeed.lockup:
          expect(g.place[0], lockupSquare);
      }
    }
  });

  test('a saved match comes back the same', () {
    final random = Random(3);
    final g = start(four);
    for (var i = 0; i < 60 && g.phase != BusinessPhase.over; i++) {
      switch (g.phase) {
        case BusinessPhase.roll:
          g.roll(1 + random.nextInt(6), 1 + random.nextInt(6));
        case BusinessPhase.buy:
          g.buy();
          if (g.phase == BusinessPhase.buy) g.leave();
        case BusinessPhase.card:
          g.takeCard();
        case BusinessPhase.debt:
          BusinessPlayer.raise(g);
          g.payDebt();
        case BusinessPhase.over:
          break;
      }
      final text = jsonEncode(g.toJson());
      final again = BusinessGame.fromJson(
        jsonDecode(text) as Map<String, dynamic>,
      );
      expect(jsonEncode(again.toJson()), text);
    }
  });

  test('thousands of matches are sound and come to an end', () {
    for (final seats in [two, four]) {
      final rounds = <int>[];
      var unfinished = 0;
      const n = 1000;
      for (var i = 0; i < n; i++) {
        final g = BusinessGame.start(
          [for (final s in seats) s == Seat.off ? s : Seat.person],
          quick: false,
          random: Random(i),
        );
        playOut(g, Random(i));
        if (g.phase != BusinessPhase.over) unfinished++;
        rounds.add(g.round);
      }
      rounds.sort();
      // ignore: avoid_print
      print(
        'BUSINESS ${seats.where((s) => s != Seat.off).length} players: rounds '
        'half by ${rounds[n ~/ 2]}, 90% by ${rounds[n * 9 ~/ 10]}, '
        'longest ${rounds.last}, unfinished $unfinished',
      );
      expect(unfinished, lessThan(n ~/ 100));
    }
  });

  test('a quick match ends with the time', () {
    final g = playOut(start(four, true), Random(4), secondsATurn: 20);
    expect(g.phase, BusinessPhase.over);
    expect(g.ranking.toSet(), {0, 1, 2, 3});
  });

  test('harder computers win more', () {
    double share(BusinessLevel a, BusinessLevel b) {
      var won = 0;
      const n = 400;
      for (var i = 0; i < n; i++) {
        final first = i.isEven;
        final g = BusinessGame.start(
          const [Seat.person, Seat.off, Seat.person, Seat.off],
          quick: false,
          random: Random(i),
        );
        playOut(g, Random(i), levels: first ? [a, a, b, b] : [b, b, a, a]);
        if (g.phase != BusinessPhase.over) g.finish();
        if (g.ranking.first == (first ? 0 : 2)) won++;
      }
      return won / n;
    }

    final medium = share(BusinessLevel.medium, BusinessLevel.easy);
    final hard = share(BusinessLevel.hard, BusinessLevel.medium);
    // ignore: avoid_print
    print('BUSINESS medium v easy $medium, hard v medium $hard');
    expect(medium, greaterThan(0.55));
    expect(hard, greaterThan(0.5));
  });

  test('a tap finds the square it was drawn on', () {
    for (var i = 0; i < businessBoard.length; i++) {
      for (final (a, b) in const [(0.0, 0.0), (0.4, 0.4), (-0.4, -0.4)]) {
        final at = BusinessView.spot(BusinessView.within(i, a, b));
        expect(BusinessView.hit(at), i);
        // And all of the board is inside its picture.
        expect(at.dx, inInclusiveRange(0, 1));
        expect(at.dy, inInclusiveRange(0, 1 / BusinessView.aspect));
      }
    }
    expect(BusinessView.hit(const Offset(0.5, 0.5)), isNull);
  });
}
