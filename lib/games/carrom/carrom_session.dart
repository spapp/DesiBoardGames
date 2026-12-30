import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/store.dart';
import '../../services/feel.dart';
import 'carrom_ai.dart';
import 'carrom_engine.dart';
import 'carrom_physics.dart';

@immutable
class CarromSetup {
  const CarromSetup({
    this.mode = CarromMode.classic,
    this.computer = true,
    this.level = CarromLevel.medium,
    this.first = 0,
  });

  final CarromMode mode;

  /// Side 1 is the computer; otherwise both sides share the phone.
  final bool computer;
  final CarromLevel level;

  /// The side that breaks, with the white coins. It changes every match.
  final int first;

  CarromSetup copyWith({
    CarromMode? mode,
    bool? computer,
    CarromLevel? level,
    int? first,
  }) => CarromSetup(
    mode: mode ?? this.mode,
    computer: computer ?? this.computer,
    level: level ?? this.level,
    first: first ?? this.first,
  );
}

/// Where the striker stands and how it is being pulled back.
@immutable
class CarromAim {
  const CarromAim(this.x, {this.angle = 0, this.power});

  final double x;
  final double angle;

  /// Null while nobody pulls.
  final double? power;
}

@immutable
class CarromSession {
  const CarromSession({
    required this.setup,
    required this.game,
    this.run,
    this.last,
  });

  final CarromSetup setup;

  /// While a strike is shown, the match as it was before it.
  final CarromGame game;

  /// The strike that is being shown.
  final Run? run;

  /// The strike shown before this moment, so that coins that came back can
  /// be told apart.
  final Run? last;

  bool get still => run == null;
  bool get over => still && game.over;
  bool get personsTurn =>
      still && !game.over && (!setup.computer || game.turn == 0);

  /// The far side strikes from the near edge when two people share a phone.
  bool get flipped => !setup.computer && game.turn == 1;
}

/// Where the computer thinks; tests replace it.
final carromBrainProvider = Provider<Future<Shot> Function(CarromQuestion q)>(
  (ref) =>
      (question) => compute(chooseStrike, question),
);

final carromProvider = NotifierProvider<CarromController, CarromSession?>(
  CarromController.new,
);

class CarromController extends Notifier<CarromSession?> {
  static const _key = 'carrom.game';

  /// Pulls shorter than this are taken back.
  static const least = 0.07;

  final ValueNotifier<CarromAim> aim = ValueNotifier(const CarromAim(0));
  final Random _random = Random();
  int _round = 0;
  bool _visible = false;

  Store get _store => ref.read(storeProvider);
  Feel get _feel => ref.read(feelProvider);

  @override
  CarromSession? build() {
    final json = ref.read(storeProvider).json(_key);
    if (json == null) return null;
    try {
      final game = CarromGame.fromJson(json['game'] as Map<String, dynamic>);
      if (game.over) return null;
      final setup = CarromSetup(
        mode: game.mode,
        computer: json['computer'] as bool,
        level: CarromLevel.values[json['level'] as int],
        first: game.first,
      );
      _ready(game);
      return CarromSession(setup: setup, game: game);
    } on Object {
      return null;
    }
  }

  void _save(CarromSetup setup, CarromGame game) {
    unawaited(
      game.over
          ? _store.remove(_key)
          : _store.setJson(_key, {
              'game': game.toJson(),
              'computer': setup.computer,
              'level': setup.level.index,
            }),
    );
  }

  /// The striker on its line, as near to the middle as there is room.
  void _ready(CarromGame game) =>
      aim.value = CarromAim(Shot.place(game.layout, game.turn, 0));

  void begin(CarromSetup setup) {
    _round++;
    final game = CarromGame(mode: setup.mode, first: setup.first);
    _ready(game);
    state = CarromSession(setup: setup, game: game);
    _save(setup, game);
    _next();
  }

  /// Another match; the other side breaks.
  void again() {
    final setup = state?.setup;
    if (setup != null) begin(setup.copyWith(first: 1 - setup.first));
  }

  /// Puts a ready position on screen, for tests.
  @visibleForTesting
  void show(CarromGame game, [CarromAim? pull]) {
    _round++;
    _ready(game);
    if (pull != null) aim.value = pull;
    state = CarromSession(setup: state!.setup, game: game);
  }

  void enter() {
    _visible = true;
    _next();
  }

  /// The game screen closed. A strike under way is already saved at its end.
  void leave() {
    if (!ref.mounted) return;
    _visible = false;
    _round++;
    final saved = _store.json(_key);
    final s = state;
    if (s == null || s.over) return;
    if (s.run != null) {
      if (saved == null) {
        // It was the last strike of the match.
        state = null;
        return;
      }
      final game = CarromGame.fromJson(saved['game'] as Map<String, dynamic>);
      _ready(game);
      state = CarromSession(setup: s.setup, game: game);
    } else {
      _ready(s.game);
    }
  }

  Future<bool> _wait(int ms) async {
    final round = _round;
    await Future<void>.delayed(Duration(milliseconds: ms));
    return ref.mounted && round == _round;
  }

  // --- what a person can do

  void slide(double x) {
    final s = state;
    if (s == null || !s.personsTurn || aim.value.power != null) return;
    aim.value = CarromAim(Shot.place(s.game.layout, s.game.turn, x));
  }

  /// [angle] from straight ahead, to the player's right.
  void pull(double angle, double power) {
    final s = state;
    if (s == null || !s.personsTurn) return;
    aim.value = CarromAim(
      aim.value.x,
      angle: angle.clamp(-Shot.widest, Shot.widest),
      power: power.clamp(0.0, 1.0),
    );
  }

  void cancel() => aim.value = CarromAim(aim.value.x);

  void release() {
    final s = state;
    final a = aim.value;
    final power = a.power;
    if (s == null || !s.personsTurn || power == null) return;
    if (power < least) return cancel();
    unawaited(
      _strike(Shot(side: s.game.turn, x: a.x, angle: a.angle, power: power)),
    );
  }

  // --- showing it

  Future<void> _strike(Shot shot) async {
    final s = state!;
    final after = s.game.copy();
    // All of it is worked out before it is shown, and saved straight away.
    final run = after.strike(shot);
    _save(s.setup, after);
    _feel.play(Sound.strike, volume: 0.4 + shot.power * 0.6);
    aim.value = CarromAim(shot.x);
    state = CarromSession(setup: s.setup, game: s.game, run: run);
    if (!await _wait(run.length.inMilliseconds)) return;
    _ready(after);
    state = CarromSession(setup: s.setup, game: after, last: run);
    if (after.over) return _finished(s.setup, after);
    switch (after.event) {
      case CarromEvent.covered:
        _feel.play(Sound.home);
      case CarromEvent.foul || CarromEvent.tooSoon || CarromEvent.queenBack:
        _feel.play(Sound.capture);
      default:
        break;
    }
    _next();
  }

  void _next() {
    final s = state;
    if (s == null || !_visible || !s.still || s.over || s.personsTurn) return;
    unawaited(_computer(s));
  }

  Future<void> _computer(CarromSession s) async {
    final round = _round;
    final results = await Future.wait([
      ref.read(carromBrainProvider)(
        CarromQuestion(
          game: s.game.toJson(),
          level: s.setup.level,
          seed: _random.nextInt(1 << 30),
        ),
      ),
      // Time to read what happened before.
      Future<Shot?>.delayed(const Duration(milliseconds: 750)),
    ]);
    if (!ref.mounted || round != _round) return;
    final shot = results.first!;
    // It slides the striker over, pulls back and lets go, like a person.
    final from = aim.value.x;
    for (var i = 1; i <= 20; i++) {
      final t = i / 20;
      aim.value = CarromAim(from + (shot.x - from) * t * t * (3 - 2 * t));
      if (!await _wait(26)) return;
    }
    if (!await _wait(120)) return;
    for (var i = 1; i <= 26; i++) {
      final t = i / 26;
      final e = t * t * (3 - 2 * t);
      aim.value = CarromAim(
        shot.x,
        angle: shot.angle + (1 - e) * 0.22,
        power: max(0.02, shot.power * e),
      );
      if (!await _wait(26)) return;
    }
    if (!await _wait(160)) return;
    await _strike(shot);
  }

  void _finished(CarromSetup setup, CarromGame game) {
    final won = game.winner == 0 || !setup.computer;
    _feel.play(won ? Sound.win : Sound.lose);
    if (!setup.computer) return;
    unawaited(_store.add('carrom.played'));
    if (game.winner == 0) unawaited(_store.add('carrom.won'));
  }
}
