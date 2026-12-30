import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/store.dart';
import '../../services/feel.dart';
import 'dice.dart';
import 'race.dart';

/// Waiting for a roll, dice turning, waiting for a token, or token moving.
enum RacePhase { roll, rolling, choose, moving, over }

@immutable
class RaceSession {
  const RaceSession({
    required this.game,
    required this.shown,
    required this.phase,
    this.face = 6,
    this.roller = 0,
    this.note = RaceEvent.none,
    this.bonus = false,
    this.ride = RaceEvent.none,
  });

  final RaceState game;

  /// Token places on screen; they walk square by square to the real ones.
  final List<List<int>> shown;
  final RacePhase phase;

  /// Value thrown, and who rolled it.
  final int face;
  final int roller;

  /// A short message: three sixes, or no move.
  final RaceEvent note;

  /// The same player has earned another throw.
  final bool bonus;

  /// A token is on a snake or a ladder right now.
  final RaceEvent ride;

  bool get personsTurn => game.seats[game.turn] == Seat.person;

  Set<int> get movable =>
      phase == RacePhase.choose && personsTurn && game.dice != null
      ? game.movable(game.dice!).toSet()
      : const {};
}

/// Runs a race game on screen: throws, walking tokens, computer turns, saving.
abstract class RaceController extends Notifier<RaceSession?> {
  /// Short name used for saving: `ludo`, `pachisi`, `snakes`.
  String get name;
  Dice get dice;
  RaceState newGame(List<Seat> seats);
  RaceState readGame(Map<String, dynamic> json);
  int chooseToken(RaceState game);

  String get _key => '$name.game';

  int _round = 0;
  bool _visible = false;

  Store get _store => ref.read(storeProvider);
  Feel get _feel => ref.read(feelProvider);

  @override
  RaceSession? build() {
    final json = ref.read(storeProvider).json(_key);
    if (json == null) return null;
    try {
      final game = readGame(json);
      return game.isSettled ? null : _still(game);
    } on Object {
      return null;
    }
  }

  /// With [after], the player who just had a turn, a second throw in a row is
  /// marked as a bonus.
  RaceSession _still(RaceState game, {int? face, int? after}) => RaceSession(
    game: game,
    shown: game.tokens,
    phase: game.isSettled
        ? RacePhase.over
        : (game.dice == null ? RacePhase.roll : RacePhase.choose),
    face: game.dice ?? face ?? 6,
    roller: after ?? game.turn,
    bonus: after == game.turn && game.dice == null && !game.isSettled,
  );

  void _save(RaceState game) {
    unawaited(
      game.isSettled
          ? _store.remove(_key)
          : _store.setJson(_key, game.toJson()),
    );
  }

  void begin(List<Seat> seats) {
    _round++;
    final game = newGame(seats);
    state = _still(game);
    _save(game);
    _next();
  }

  /// The game screen opened: carry on where the game stopped.
  void enter() {
    _visible = true;
    _next();
  }

  /// The game screen closed: stop moving, keep the last settled position.
  void leave() {
    if (!ref.mounted) return;
    _visible = false;
    _round++;
    final s = state;
    if (s != null) state = _still(s.game, face: s.face);
  }

  Future<bool> _wait(int ms) async {
    final round = _round;
    await Future<void>.delayed(Duration(milliseconds: ms));
    return ref.mounted && round == _round;
  }

  /// Starts whatever happens by itself: a computer turn, or a forced move.
  void _next() {
    final s = state;
    if (s == null || !_visible) return;
    if (s.phase == RacePhase.roll && !s.personsTurn) {
      unawaited(_computerRoll());
    } else if (s.phase == RacePhase.choose) {
      unawaited(_choose());
    }
  }

  Future<void> _computerRoll() async {
    if (await _wait(420)) await _roll();
  }

  void roll() {
    final s = state;
    if (s == null || s.phase != RacePhase.roll || !s.personsTurn) return;
    unawaited(_roll());
  }

  Future<void> _roll() async {
    final before = state!;
    final value = dice.roll();
    final who = before.game.turn;
    // Settled before the dice stop, so leaving the screen cannot undo a roll.
    final game = before.game.roll(value);
    _save(game);
    RaceSession turning(RaceEvent note) => RaceSession(
      game: game,
      shown: game.tokens,
      phase: RacePhase.rolling,
      face: value,
      roller: who,
      note: note,
    );
    _feel.play(Sound.dice);
    state = turning(RaceEvent.none);
    if (!await _wait(620)) return;
    if (game.dice == null) {
      // Nothing to move: leave the number up for a moment, then pass on.
      state = turning(game.event);
      if (!await _wait(900)) return;
    }
    state = _still(game, face: value, after: who);
    _next();
  }

  Future<void> _choose() async {
    final s = state!;
    final options = s.game.movable(s.game.dice!);
    if (!s.personsTurn) {
      if (await _wait(380)) await _move(chooseToken(s.game));
      return;
    }
    // With only one real choice, make it for the player.
    final mine = s.game.tokens[s.game.turn];
    if (options.map((t) => mine[t]).toSet().length == 1) {
      if (await _wait(260)) await _move(options.first);
    }
  }

  void pick(int token) {
    final s = state;
    if (s == null || !s.movable.contains(token)) return;
    _round++; // Cancels an automatic move that is about to start.
    unawaited(_move(token));
  }

  Future<void> _move(int token) async {
    final before = state!;
    final player = before.game.turn;
    final game = before.game.move(token);
    // Saved straight away, so closing the app mid-walk loses nothing.
    _save(game);
    final from = before.game.tokens[player][token];
    final to = game.tokens[player][token];
    final stop = before.game.stop(token);
    final walked = [
      for (final row in before.game.tokens) [...row],
    ];
    // Long Pachisi walks go faster, so no move takes much over a second.
    final pace = (1100 ~/ (stop - from)).clamp(45, 150);
    for (var at = from + 1; at <= stop; at++) {
      walked[player][token] = at;
      state = RaceSession(
        game: game,
        shown: [
          for (final row in walked) [...row],
        ],
        phase: RacePhase.moving,
        face: before.face,
        roller: player,
      );
      _feel.play(Sound.step);
      if (!await _wait(pace)) return;
    }
    if (to != stop) {
      final climbing = to > stop;
      if (!await _wait(180)) return;
      state = RaceSession(
        game: game,
        shown: game.tokens,
        phase: RacePhase.moving,
        face: before.face,
        roller: player,
        ride: climbing ? RaceEvent.ladder : RaceEvent.snake,
      );
      _feel.play(climbing ? Sound.home : Sound.capture);
      if (!await _wait(climbing ? 760 : 1160)) return;
    }
    switch (game.event) {
      case RaceEvent.capture:
        _feel.play(Sound.capture);
      case RaceEvent.tokenHome:
        _feel.play(Sound.home);
      case RaceEvent.finished:
        _finished(player);
      case RaceEvent.none ||
          RaceEvent.noMove ||
          RaceEvent.threeSixes ||
          RaceEvent.snake ||
          RaceEvent.ladder:
        break;
    }
    state = _still(game, face: before.face, after: player);
    if (await _wait(280)) _next();
  }

  void _finished(int player) {
    final game = state!.game;
    final person = game.seats[player] == Seat.person;
    _feel.play(person ? Sound.win : Sound.home);
    // The record counts games of one person against computers.
    if (game.ranking.first != player ||
        game.seats.where((s) => s == Seat.person).length != 1) {
      return;
    }
    unawaited(_store.add('$name.played'));
    if (person) unawaited(_store.add('$name.won'));
  }
}
