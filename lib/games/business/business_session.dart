import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/store.dart';
import '../../services/feel.dart';
import '../ludo/ludo_controller.dart' show diceProvider;
import '../race/race.dart' show Seat;
import '../race/race_session.dart' show RaceController;
import 'business_ai.dart';
import 'business_board.dart';
import 'business_engine.dart';

@immutable
class BusinessSetup {
  const BusinessSetup({
    this.seats = const [Seat.person, Seat.off, Seat.computer, Seat.off],
    this.level = BusinessLevel.medium,
    this.quick = true,
  });

  final List<Seat> seats;
  final BusinessLevel level;
  final bool quick;
}

/// Waiting for a decision, or showing what a decision led to.
enum BusinessStage {
  still,
  rolling,
  walking,

  /// A rent bill lies on the table before the money moves.
  billing,
  paying,
}

/// What the message line tells: who did what, and with how much.
typedef BusinessNote = ({BusinessEvent event, int player, int to, int amount});

@immutable
class BusinessSession {
  const BusinessSession({
    required this.game,
    required this.shown,
    required this.cash,
    required this.active,
    this.stage = BusinessStage.still,
    this.note,
    this.payments = const [],
  });

  final BusinessGame game;

  /// Token places and cash on screen; they follow the real ones step by step.
  final List<int> shown;
  final List<int> cash;

  /// Whose turn is on screen.
  final int active;
  final BusinessStage stage;
  final BusinessNote? note;

  /// Coins in the air right now.
  final List<Payment> payments;

  bool get still => stage == BusinessStage.still;
  bool get over => game.phase == BusinessPhase.over;
  bool get personsTurn =>
      still && !over && game.seats[game.turn] == Seat.person;
}

final businessProvider = NotifierProvider<BusinessController, BusinessSession?>(
  BusinessController.new,
);

/// Runs a match on screen, in the way [RaceController] runs the race games.
class BusinessController extends Notifier<BusinessSession?> {
  static const _key = 'business.game';

  final Random _random = Random();
  late final BusinessPlayer _brain = BusinessPlayer(_random);

  /// Seconds played, for the clock of a quick match.
  final ValueNotifier<int> clock = ValueNotifier(0);
  Timer? _ticker;
  int _round = 0;
  bool _visible = false;

  /// Done when the visitor agrees to pay the rent.
  Completer<void>? _agreed;

  Store get _store => ref.read(storeProvider);
  Feel get _feel => ref.read(feelProvider);

  @override
  BusinessSession? build() {
    ref.onDispose(() => _ticker?.cancel());
    final json = ref.read(storeProvider).json(_key);
    if (json == null) return null;
    try {
      final game = BusinessGame.fromJson(json);
      clock.value = game.seconds;
      return game.phase == BusinessPhase.over ? null : _still(game);
    } on Object {
      return null;
    }
  }

  BusinessSession _still(BusinessGame game, [BusinessNote? note]) =>
      BusinessSession(
        game: game,
        shown: [...game.place],
        cash: [...game.cash],
        active: game.turn,
        note: note,
      );

  void _save(BusinessGame game) {
    unawaited(
      game.phase == BusinessPhase.over
          ? _store.remove(_key)
          : _store.setJson(_key, game.toJson()),
    );
  }

  void begin(BusinessSetup setup) {
    _round++;
    settleBill();
    final game = BusinessGame.start(
      setup.seats,
      level: setup.level,
      quick: setup.quick,
      random: _random,
    );
    clock.value = 0;
    state = _still(game);
    _save(game);
    _next();
  }

  /// Puts a ready position on screen, for tests.
  @visibleForTesting
  void show(BusinessGame game) {
    _round++;
    settleBill();
    state = _still(game);
  }

  void enter() {
    _visible = true;
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      final s = state;
      if (s == null || s.over) return;
      clock.value = ++s.game.seconds;
    });
    _next();
  }

  /// The game screen closed: stop moving, keep the last settled position.
  void leave() {
    _ticker?.cancel();
    _ticker = null;
    if (!ref.mounted) return;
    _visible = false;
    _round++;
    settleBill();
    final s = state;
    if (s != null) {
      _save(s.game);
      state = _still(s.game);
    }
  }

  Future<bool> _wait(int ms) async {
    final round = _round;
    await Future<void>.delayed(Duration(milliseconds: ms));
    return ref.mounted && round == _round;
  }

  /// Lets a computer player carry on.
  void _next() {
    final s = state;
    if (s == null || !_visible || !s.still || s.over || s.personsTurn) return;
    unawaited(_computer());
  }

  Future<void> _computer() async {
    final g = state!.game;
    switch (g.phase) {
      case BusinessPhase.roll:
        if (!await _wait(520)) return;
        final trial = g.copy();
        final improve = _brain.improve(trial);
        if (improve != null) {
          improve();
          return _show(g, trial);
        }
        if (_brain.wantsToPayBail(g)) return _act((g) => g.payBail());
        return _roll();
      case BusinessPhase.buy:
        if (!await _wait(900)) return;
        final buys = _brain.wantsToBuy(g);
        return _act((g) => buys ? g.buy() : g.leave());
      case BusinessPhase.card:
        if (!await _wait(2100)) return;
        return _act((g) => g.takeCard());
      case BusinessPhase.debt:
        if (!await _wait(900)) return;
        return _act((g) {
          BusinessPlayer.raise(g);
          g.payDebt();
        });
      case BusinessPhase.over:
        return;
    }
  }

  // --- what a person can do

  void _mine(BusinessPhase phase, void Function(BusinessGame g) action) {
    final s = state;
    if (s == null || !s.personsTurn || s.game.phase != phase) return;
    unawaited(_act(action));
  }

  void roll() {
    final s = state;
    if (s == null || !s.personsTurn || s.game.phase != BusinessPhase.roll) {
      return;
    }
    unawaited(_roll());
  }

  void payBail() => _mine(BusinessPhase.roll, (g) => g.payBail());
  void buy() => _mine(BusinessPhase.buy, (g) => g.buy());
  void pass() => _mine(BusinessPhase.buy, (g) => g.leave());
  void takeCard() => _mine(BusinessPhase.card, (g) => g.takeCard());

  /// The visitor has read the rent bill.
  void settleBill() {
    final agreed = _agreed;
    if (agreed != null && !agreed.isCompleted) agreed.complete();
  }

  void payDebt() => _mine(BusinessPhase.debt, (g) => g.payDebt());

  /// Building, selling and mortgages show at once, without a pause.
  void manage(void Function(BusinessGame g) action) {
    final s = state;
    if (s == null || !s.personsTurn || !s.game.canManage) return;
    final game = s.game.copy();
    action(game);
    if (listEquals(game.cash, s.game.cash)) return;
    _feel.play(Sound.place);
    _save(game);
    state = _still(game);
  }

  // --- showing it

  Future<void> _roll() {
    final dice = ref.read(diceProvider);
    final a = dice.roll();
    final b = dice.roll();
    return _act((g) => g.roll(a, b), rolls: true);
  }

  Future<void> _act(
    void Function(BusinessGame g) action, {
    bool rolls = false,
  }) {
    final before = state!.game;
    final after = before.copy();
    action(after);
    return _show(before, after, rolls: rolls);
  }

  Future<void> _show(
    BusinessGame before,
    BusinessGame after, {
    bool rolls = false,
  }) async {
    final who = before.turn;
    // Saved straight away, so closing the app mid-walk loses nothing.
    _save(after);
    final cash = [...before.cash];
    final shown = [...before.place];
    BusinessSession view(
      BusinessStage stage, {
      BusinessNote? note,
      List<Payment> payments = const [],
    }) => BusinessSession(
      game: after,
      shown: [...shown],
      cash: [...cash],
      active: who,
      stage: stage,
      note: note,
      payments: payments,
    );

    if (rolls) {
      _feel.play(Sound.dice);
      state = view(BusinessStage.rolling);
      if (!await _wait(980)) return;
    }
    var payments = after.payments;
    if (after.fined) {
      // The fine first, by itself, so that it is clear where it goes.
      final fine = payments.first;
      payments = payments.sublist(1);
      cash[who] -= fine.amount;
      _feel.play(Sound.place);
      state = view(
        BusinessStage.paying,
        note: (
          event: BusinessEvent.paid,
          player: who,
          to: BusinessGame.bank,
          amount: fine.amount,
        ),
        payments: [fine],
      );
      if (!await _wait(1300)) return;
    }
    final steps = after.steps;
    for (var i = 0; i < steps.abs(); i++) {
      shown[who] = (shown[who] + steps.sign) % businessBoard.length;
      _feel.play(Sound.step);
      state = view(BusinessStage.walking);
      // A trip round the board goes faster than a throw.
      if (!await _wait(steps.abs() > 12 ? 70 : 150)) return;
    }
    if (shown[who] != after.place[who]) {
      if (!await _wait(260)) return;
      shown[who] = after.place[who];
      _feel.play(Sound.capture);
      state = view(BusinessStage.walking);
      if (!await _wait(620)) return;
    }

    if (after.bill > 0) {
      // The visitor sees whose place it is and what it costs.
      final round = _round;
      final person = before.seats[who] == Seat.person;
      final agreed = _agreed = Completer<void>();
      _feel.play(Sound.capture);
      state = view(BusinessStage.billing);
      if (person) {
        await agreed.future;
      } else {
        await Future.any([
          agreed.future,
          Future<void>.delayed(const Duration(milliseconds: 1900)),
        ]);
      }
      if (!ref.mounted || round != _round) return;
      _agreed = null;
    }

    final rent = payments.where((p) => p.from == who).lastOrNull;
    // A bill that cannot be paid yet turns into a debt, with its own words.
    final waits = after.bill > 0 && after.phase == BusinessPhase.debt;
    final note = after.event == BusinessEvent.none || waits
        ? null
        : (
            event: after.event,
            player: who,
            to: rent?.to ?? BusinessGame.bank,
            amount: payments.isEmpty
                ? 0
                : payments
                      .where((p) => (p.to == who) == _gains(after.event))
                      .fold(0, (sum, p) => sum + p.amount),
          );
    if (payments.isNotEmpty) {
      cash.setAll(0, after.cash);
      _feel.play(
        after.event == BusinessEvent.bought ? Sound.home : Sound.place,
      );
      state = view(BusinessStage.paying, note: note, payments: payments);
      if (!await _wait(note == null ? 860 : 1200)) return;
    } else if (note != null) {
      state = view(BusinessStage.paying, note: note);
      if (!await _wait(760)) return;
    }
    if (after.phase == BusinessPhase.over) _finished(after);
    state = _still(after, note);
    if (await _wait(120)) _next();
  }

  static bool _gains(BusinessEvent event) =>
      event == BusinessEvent.salary || event == BusinessEvent.received;

  void _finished(BusinessGame game) {
    final first = game.ranking.first;
    final person = game.seats[first] == Seat.person;
    _feel.play(person ? Sound.win : Sound.lose);
    if (game.seats.where((s) => s == Seat.person).length != 1) return;
    unawaited(_store.add('business.played'));
    if (person) unawaited(_store.add('business.won'));
  }
}
