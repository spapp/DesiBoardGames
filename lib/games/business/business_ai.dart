import 'dart:math';

import 'business_board.dart';
import 'business_engine.dart';

/// Decides for a computer player. Every level follows the same rules and the
/// same dice; they differ in how much cash they keep and how well they plan.
class BusinessPlayer {
  BusinessPlayer(this._random);

  final Random _random;

  /// Cash to hold back: enough for the worst rent it could meet, or a guess.
  int _reserve(BusinessGame g) {
    switch (g.level) {
      case BusinessLevel.easy:
        return 4000;
      case BusinessLevel.medium:
        return 2000;
      case BusinessLevel.hard:
        // The dearest rent within reach of the next throw.
        var worst = 500;
        for (var n = 2; n <= 12; n++) {
          final s = (g.place[g.turn] + n) % businessBoard.length;
          if (g.owner[s] != g.turn) worst = max(worst, g.rent(s));
        }
        return min(worst, 6000);
    }
  }

  bool wantsToBuy(BusinessGame g) {
    final s = g.here;
    final left = g.cash[g.turn] - s.price;
    if (left < 0) return false;
    if (g.level == BusinessLevel.easy) {
      return left >= 3000 && _random.nextDouble() < 0.7;
    }
    if (g.level == BusinessLevel.medium) return left >= 1500;
    if (s.group < 0) return left >= 1200;
    final owners = {for (final o in businessGroups[s.group]) g.owner[o]};
    // Completes its own pair, or keeps a rival from one.
    final matters = owners.any((o) => o >= 0);
    return left >= (matters ? 300 : 900);
  }

  /// One building or redemption to make before throwing, or null.
  void Function()? improve(BusinessGame g) {
    final spare = g.cash[g.turn] - _reserve(g);
    if (g.level == BusinessLevel.easy && _random.nextDouble() < 0.5) {
      return null;
    }
    int? best;
    var value = 0.0;
    for (final s in g.owned(g.turn)) {
      if (!g.canBuild(s) || houseCost(s) > spare) continue;
      final n = g.built[s];
      final gain = (cityRent(s, n + 1) - cityRent(s, n)) / houseCost(s);
      if (gain > value) {
        value = gain;
        best = s;
      }
    }
    final build = best;
    if (build != null) return () => g.build(build);
    for (final s in g.owned(g.turn)) {
      if (g.canRedeem(s) && BusinessGame.redeemCost(s) < spare - 1000) {
        return () => g.redeem(s);
      }
    }
    return null;
  }

  /// Early on it pays to leave the lock-up; later it is a safe place.
  bool wantsToPayBail(BusinessGame g) {
    if (!g.canPayBail) return false;
    if (g.passes[g.turn] == 0 && g.cash[g.turn] < 2000) return false;
    final free = [
      for (final (i, s) in businessBoard.indexed)
        if (s.forSale && g.owner[i] < 0) i,
    ];
    return free.length > 8;
  }

  /// Raises money for a debt, the least useful things first.
  static void raise(BusinessGame g) {
    while (g.phase == BusinessPhase.debt && !g.canPayDebt) {
      final mine = g.owned(g.turn);
      int cost(int s) {
        final group = businessBoard[s].group;
        final pair = group >= 0 && g.mayBuildIn(g.turn, group) ? 10000 : 0;
        return businessBoard[s].price + pair;
      }

      final pledges = mine.where(g.canPledge).toList()
        ..sort((a, b) => cost(a).compareTo(cost(b)));
      final houses = mine.where(g.canSell).toList()
        ..sort((a, b) => houseCost(a).compareTo(houseCost(b)));
      if (pledges.isNotEmpty &&
          (cost(pledges.first) < 10000 || houses.isEmpty)) {
        g.pledge(pledges.first);
      } else if (houses.isNotEmpty) {
        g.sell(houses.first);
      } else {
        return;
      }
    }
  }
}
