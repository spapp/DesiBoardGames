import 'dart:math';

import '../race/race.dart' show Seat;
import 'business_board.dart';

enum BusinessLevel { easy, medium, hard }

enum BusinessPhase {
  /// Throw the dice. Building and mortgages are possible now too.
  roll,

  /// On something nobody owns: buy it or leave it.
  buy,

  /// A card is turned up; its deed follows.
  card,

  /// More is owed than there is cash: sell or mortgage first.
  debt,
  over,
}

/// What just happened, for the message, the sounds and the flying coins.
enum BusinessEvent {
  none,
  bought,
  rent,
  salary,
  lockedUp,
  stillLocked,
  freed,
  rest,
  broke,
  paid,
  received,

  /// A pass out of the lock-up was drawn and kept.
  gotPass,
}

/// Money on its way from one player to another. -1 is the bank.
typedef Payment = ({int from, int to, int amount});

/// A match of Business. Actions change it in place; [copy] keeps a snapshot.
class BusinessGame {
  BusinessGame._({
    required this.seats,
    required this.level,
    required this.quick,
    required this.deck,
    required this.chest,
    required this.passes,
    required this.cash,
    required this.place,
    required this.locked,
    required this.ranking,
    required this.owner,
    required this.built,
    required this.pledged,
  });

  factory BusinessGame.start(
    List<Seat> seats, {
    BusinessLevel level = BusinessLevel.medium,
    bool quick = true,
    required Random random,
  }) {
    final game = BusinessGame._(
      seats: [...seats],
      level: level,
      quick: quick,
      deck: [...luckPack]..shuffle(random),
      chest: [...chestPack]..shuffle(random),
      passes: List.filled(players, 0),
      cash: [for (final s in seats) s == Seat.off ? 0 : Bank.purse],
      place: List.filled(players, 0),
      locked: List.filled(players, 0),
      ranking: [],
      owner: List.filled(businessBoard.length, -1),
      built: List.filled(businessBoard.length, 0),
      pledged: List.filled(businessBoard.length, false),
    );
    return game..turn = seats.indexWhere((s) => s != Seat.off);
  }

  /// Throws if a saved match does not make sense.
  factory BusinessGame.fromJson(Map<String, dynamic> json) {
    List<int> ints(String key, int length) {
      final list = [for (final v in json[key] as List) v as int];
      if (length >= 0 && list.length != length) throw FormatException(key);
      return list;
    }

    final squares = businessBoard.length;
    // Matches saved before there were two packs get freshly mixed ones.
    final old = json['chest'] == null;
    final game =
        BusinessGame._(
            seats: [for (final i in ints('seats', players)) Seat.values[i]],
            level: BusinessLevel.values[json['level'] as int],
            quick: json['quick'] as bool,
            deck: old
                ? ([...luckPack]..shuffle())
                : ints('deck', luckPack.length),
            chest: old
                ? ([...chestPack]..shuffle())
                : ints('chest', chestPack.length),
            passes: old ? List.filled(players, 0) : ints('passes', players),
            cash: ints('cash', players),
            place: ints('place', players),
            locked: ints('locked', players),
            ranking: ints('ranking', -1),
            owner: ints('owner', squares),
            built: ints('built', squares),
            pledged: [for (final v in ints('pledged', squares)) v == 1],
          )
          ..turn = json['turn'] as int
          ..phase = BusinessPhase.values[json['phase'] as int]
          ..dice = (json['a'] as int, json['b'] as int)
          ..doubles = json['doubles'] as int
          ..again = json['again'] as bool
          ..nextCard = json['nextCard'] as int
          ..nextChest = json['nextChest'] as int? ?? 0
          ..debt = json['debt'] as int
          ..debtTo = json['debtTo'] as int
          ..round = json['round'] as int
          ..seconds = json['seconds'] as int;
    if (game.place.any((p) => p < 0 || p >= squares) ||
        game.seats[game.turn] == Seat.off) {
      throw const FormatException('Not a Business match');
    }
    return game;
  }

  static const players = 4;

  /// Owed to every other player, not to one.
  static const everyone = -2;
  static const bank = -1;

  final List<Seat> seats;
  final BusinessLevel level;
  final bool quick;

  /// The luck cards and the treasure cards, in the order they come up.
  final List<int> deck;
  final List<int> chest;

  /// Passes out of the lock-up that each player keeps.
  final List<int> passes;
  final List<int> cash;
  final List<int> place;

  /// 0 free; otherwise which try to get out of the lock-up comes next.
  final List<int> locked;

  /// Players who are out, and at the end everybody: first place first.
  final List<int> ranking;
  final List<int> owner;
  final List<int> built;
  final List<bool> pledged;

  int turn = 0;
  BusinessPhase phase = BusinessPhase.roll;
  (int, int) dice = (3, 4);
  int doubles = 0;

  /// A double was thrown, so the same player throws once more.
  bool again = false;
  int nextCard = 0;
  int nextChest = 0;
  int debt = 0;
  int debtTo = bank;
  int round = 1;

  /// Time played, kept by the screen.
  int seconds = 0;

  // What the last action did; not saved.
  BusinessEvent event = BusinessEvent.none;
  List<Payment> payments = [];

  /// The rent the last action asked for, paid or not; 0 when there was none.
  int bill = 0;
  int billTo = bank;

  /// The third try in the lock-up failed, so the fine was taken first.
  bool fined = false;

  /// Squares walked by the last action, or 0 for a jump to the lock-up.
  int steps = 0;

  Map<String, dynamic> toJson() => {
    'seats': [for (final s in seats) s.index],
    'level': level.index,
    'quick': quick,
    'deck': deck,
    'chest': chest,
    'passes': passes,
    'cash': cash,
    'place': place,
    'locked': locked,
    'ranking': ranking,
    'owner': owner,
    'built': built,
    'pledged': [for (final p in pledged) p ? 1 : 0],
    'turn': turn,
    'phase': phase.index,
    'a': dice.$1,
    'b': dice.$2,
    'doubles': doubles,
    'again': again,
    'nextCard': nextCard,
    'nextChest': nextChest,
    'debt': debt,
    'debtTo': debtTo,
    'round': round,
    'seconds': seconds,
  };

  BusinessGame copy() => BusinessGame.fromJson(toJson())
    ..event = event
    ..payments = payments
    ..steps = steps
    ..bill = bill
    ..billTo = billTo
    ..fined = fined;

  bool playing(int p) => seats[p] != Seat.off && !ranking.contains(p);
  Iterable<int> get _inPlay => [
    for (var p = 0; p < players; p++)
      if (playing(p)) p,
  ];

  /// The card that is turned up, from the pack of the square.
  int get card => here.kind == SquareKind.chest
      ? chest[nextChest % chest.length]
      : deck[nextCard % deck.length];
  BoardSquare get here => businessBoard[place[turn]];

  /// Cities, hubs and utilities of a player.
  List<int> owned(int p) => [
    for (var s = 0; s < owner.length; s++)
      if (owner[s] == p) s,
  ];

  /// Everything a player has, at what the bank would pay or has been paid.
  int worth(int p) {
    var sum = cash[p];
    for (final s in owned(p)) {
      sum += pledged[s] ? pledgeValue(s) : businessBoard[s].price;
      sum += built[s] * houseCost(s);
    }
    return sum;
  }

  static int pledgeValue(int square) => businessBoard[square].price ~/ 2;
  static int redeemCost(int square) =>
      (businessBoard[square].price * 55 / 100 / 10).ceil() * 10;

  int _mine(int p, int group) =>
      businessGroups[group].where((s) => owner[s] == p).length;

  bool ownsGroup(int p, int group) =>
      _mine(p, group) == businessGroups[group].length;

  /// Two cities of a colour are enough to build, as nobody can trade.
  bool mayBuildIn(int p, int group) => _mine(p, group) >= 2;

  int rent(int square) {
    final p = owner[square];
    if (p < 0 || pledged[square]) return 0;
    final s = businessBoard[square];
    switch (s.kind) {
      case SquareKind.hub:
        return 250 << (_owns(p, SquareKind.hub) - 1);
      case SquareKind.utility:
        final both = _owns(p, SquareKind.utility) > 1;
        return (dice.$1 + dice.$2) * (both ? 100 : 40);
      default:
        final base = cityRent(square, built[square]);
        return built[square] == 0 && ownsGroup(p, s.group) ? base * 2 : base;
    }
  }

  int _owns(int p, SquareKind kind) =>
      owned(p).where((s) => businessBoard[s].kind == kind).length;

  void _clear() {
    event = BusinessEvent.none;
    payments = [];
    steps = 0;
    bill = 0;
    billTo = bank;
    fined = false;
  }

  void _pay(int from, int to, int amount) {
    if (amount == 0) return;
    if (from >= 0) cash[from] -= amount;
    if (to >= 0) cash[to] += amount;
    payments = [...payments, (from: from, to: to, amount: amount)];
  }

  // --- the turn

  void roll(int a, int b) {
    assert(phase == BusinessPhase.roll);
    _clear();
    dice = (a, b);
    again = false;
    final double_ = a == b;
    if (locked[turn] > 0) {
      if (double_) {
        locked[turn] = 0;
        event = BusinessEvent.freed;
      } else if (locked[turn] < 3) {
        locked[turn]++;
        event = BusinessEvent.stillLocked;
        return _next();
      } else {
        // The third try: out, but the fine is due.
        locked[turn] = 0;
        if (cash[turn] < Bank.bail) {
          return _owe(Bank.bail, bank);
        }
        _pay(turn, bank, Bank.bail);
        fined = true;
      }
    } else if (double_) {
      doubles++;
      if (doubles == 3) return _lockUp();
      again = true;
    }
    _walk(a + b);
  }

  /// Pays the fine before throwing, or hands in a pass.
  bool get canPayBail =>
      phase == BusinessPhase.roll &&
      locked[turn] > 0 &&
      (passes[turn] > 0 || cash[turn] >= Bank.bail);

  void payBail() {
    if (!canPayBail) return;
    _clear();
    locked[turn] = 0;
    if (passes[turn] > 0) {
      passes[turn]--;
    } else {
      _pay(turn, bank, Bank.bail);
    }
    event = BusinessEvent.freed;
  }

  int get salary => round > Bank.lastSalaryRound ? 0 : Bank.salary;

  void _walk(int n) {
    final to = place[turn] + n;
    if (to >= businessBoard.length) {
      _pay(bank, turn, salary);
      event = BusinessEvent.salary;
    }
    place[turn] = to % businessBoard.length;
    steps = n;
    _land();
  }

  void _land() {
    final square = place[turn];
    switch (here.kind) {
      case SquareKind.city || SquareKind.hub || SquareKind.utility:
        final who = owner[square];
        if (who == bank) {
          phase = BusinessPhase.buy;
        } else if (who != turn && !pledged[square]) {
          event = BusinessEvent.rent;
          bill = rent(square);
          billTo = who;
          _owe(bill, who);
        } else {
          _settle();
        }
      case SquareKind.card || SquareKind.chest:
        phase = BusinessPhase.card;
      case SquareKind.caught:
        _lockUp();
      case SquareKind.fair:
        event = BusinessEvent.rest;
        _settle();
      case SquareKind.start || SquareKind.lockup:
        _settle();
    }
  }

  void _lockUp() {
    // The walk to the square is shown first, then the jump.
    place[turn] = lockupSquare;
    locked[turn] = 1;
    event = BusinessEvent.lockedUp;
    again = false;
    _next();
  }

  /// This throw is dealt with: throw again after a double, or pass on.
  void _settle() {
    if (again) {
      phase = BusinessPhase.roll;
    } else {
      _next();
    }
  }

  void _next() {
    doubles = 0;
    again = false;
    phase = BusinessPhase.roll;
    final before = turn;
    do {
      turn = (turn + 1) % players;
    } while (!playing(turn));
    if (turn <= before) {
      round++;
      if (quick && seconds >= Bank.quickSeconds) finish();
    }
  }

  void buy() {
    if (phase != BusinessPhase.buy || cash[turn] < here.price) return;
    _clear();
    _pay(turn, bank, here.price);
    owner[place[turn]] = turn;
    event = BusinessEvent.bought;
    _settle();
  }

  void leave() {
    if (phase != BusinessPhase.buy) return;
    _clear();
    _settle();
  }

  /// Does what the card that is turned up says.
  void takeCard() {
    if (phase != BusinessPhase.card) return;
    _clear();
    final (deed, n) = businessCards[card];
    if (here.kind == SquareKind.chest) {
      nextChest++;
    } else {
      nextCard++;
    }
    switch (deed) {
      case CardDeed.money:
        if (n < 0) {
          event = BusinessEvent.paid;
          return _owe(-n, bank);
        }
        event = BusinessEvent.received;
        _pay(bank, turn, n);
        _settle();
      case CardDeed.fromEach:
        event = BusinessEvent.received;
        for (final p in _inPlay) {
          if (p != turn) _pay(p, turn, min(n, cash[p]));
        }
        _settle();
      case CardDeed.toEach:
        event = BusinessEvent.paid;
        _owe(n * (_inPlay.length - 1), everyone);
      case CardDeed.repairs:
        event = BusinessEvent.paid;
        var sum = 0;
        for (final s in owned(turn)) {
          sum += built[s] == Bank.hotel ? n * 4 : n * built[s];
        }
        _owe(sum, bank);
      case CardDeed.tax:
        event = BusinessEvent.paid;
        _owe(n * owned(turn).length, bank);
      case CardDeed.pass:
        event = BusinessEvent.gotPass;
        passes[turn]++;
        _settle();
      case CardDeed.toHub:
        var way = 1;
        while (businessBoard[(place[turn] + way) % businessBoard.length].kind !=
            SquareKind.hub) {
          way++;
        }
        _walk(way);
      case CardDeed.toStart:
        _walk(businessBoard.length - place[turn]);
      case CardDeed.toGoa:
        final way = (n - place[turn]) % businessBoard.length;
        _walk(way == 0 ? businessBoard.length : way);
      case CardDeed.back:
        place[turn] = (place[turn] - n) % businessBoard.length;
        steps = -n;
        _land();
      case CardDeed.lockup:
        _lockUp();
    }
  }

  // --- debts

  void _owe(int amount, int to) {
    if (cash[turn] >= amount) {
      _hand(amount, to);
      return _settle();
    }
    if (cash[turn] + _couldRaise(turn) >= amount) {
      debt = amount;
      debtTo = to;
      phase = BusinessPhase.debt;
    } else {
      _broke(to);
    }
  }

  void _hand(int amount, int to) {
    if (to != everyone) return _pay(turn, to, amount);
    final others = [..._inPlay.where((p) => p != turn)];
    for (final p in others) {
      _pay(turn, p, amount ~/ others.length);
    }
  }

  int _couldRaise(int p) {
    var sum = 0;
    for (final s in owned(p)) {
      sum += built[s] * (houseCost(s) ~/ 2);
      if (!pledged[s]) sum += pledgeValue(s);
    }
    return sum;
  }

  bool get canPayDebt => phase == BusinessPhase.debt && cash[turn] >= debt;

  void payDebt() {
    if (!canPayDebt) return;
    _clear();
    event = BusinessEvent.paid;
    _hand(debt, debtTo);
    debt = 0;
    _settle();
  }

  /// Everything goes to the player it is owed to, or back to the bank.
  void _broke(int to) {
    final p = turn;
    for (final s in owned(p)) {
      cash[p] += built[s] * (houseCost(s) ~/ 2);
      built[s] = 0;
      owner[s] = to >= 0 ? to : bank;
      if (to < 0) pledged[s] = false;
    }
    _pay(p, to >= 0 ? to : bank, cash[p]);
    ranking.insert(0, p);
    debt = 0;
    event = BusinessEvent.broke;
    final left = _inPlay;
    if (left.length == 1 || !left.any((q) => seats[q] == Seat.person)) {
      // With only computers left, nobody is watching.
      return finish();
    }
    _next();
  }

  /// Ends the match: the richest first.
  void finish() {
    final left = [..._inPlay]..sort((a, b) => worth(b).compareTo(worth(a)));
    ranking.insertAll(0, left);
    phase = BusinessPhase.over;
  }

  // --- building, selling and mortgages, on the player's own turn

  bool get canManage =>
      phase == BusinessPhase.roll || phase == BusinessPhase.debt;

  bool _group(int square, bool Function(int s) test) =>
      businessGroups[businessBoard[square].group].every(
        (s) => owner[s] != turn || test(s),
      );

  /// Houses go up evenly over the cities of a colour.
  bool canBuild(int s) =>
      phase == BusinessPhase.roll &&
      businessBoard[s].kind == SquareKind.city &&
      owner[s] == turn &&
      built[s] < Bank.hotel &&
      mayBuildIn(turn, businessBoard[s].group) &&
      cash[turn] >= houseCost(s) &&
      _group(s, (o) => !pledged[o] && built[o] >= built[s]);

  void build(int s) {
    if (!canBuild(s)) return;
    _clear();
    _pay(turn, bank, houseCost(s));
    built[s]++;
  }

  bool canSell(int s) =>
      canManage &&
      owner[s] == turn &&
      built[s] > 0 &&
      _group(s, (o) => built[o] <= built[s]);

  void sell(int s) {
    if (!canSell(s)) return;
    _clear();
    built[s]--;
    _pay(bank, turn, houseCost(s) ~/ 2);
  }

  bool canPledge(int s) =>
      canManage &&
      owner[s] == turn &&
      !pledged[s] &&
      (businessBoard[s].kind != SquareKind.city ||
          _group(s, (o) => built[o] == 0));

  void pledge(int s) {
    if (!canPledge(s)) return;
    _clear();
    pledged[s] = true;
    _pay(bank, turn, pledgeValue(s));
  }

  bool canRedeem(int s) =>
      phase == BusinessPhase.roll &&
      owner[s] == turn &&
      pledged[s] &&
      cash[turn] >= redeemCost(s);

  void redeem(int s) {
    if (!canRedeem(s)) return;
    _clear();
    _pay(turn, bank, redeemCost(s));
    pledged[s] = false;
  }
}
