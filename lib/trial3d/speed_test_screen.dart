import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/game_kind.dart';
import '../app/store.dart';
import '../games/ludo/ludo_controller.dart';
import '../games/race/race.dart';
import '../games/race/race_session.dart';
import '../services/feel.dart';
import '../widgets/art.dart';
import '../widgets/room.dart';
import 'frame_meter.dart';
import 'ludo_3d.dart';
import 'ludo_stage.dart';
import 'trial.dart';
import 'trial_log.dart';

/// Opens first in a trial build. The game plays itself in 3D twice, with full
/// quality and then with light quality, and reports how smooth each was.
/// Only a developer sees this page, so its words are not translated.
class SpeedTestScreen extends StatefulWidget {
  const SpeedTestScreen({super.key});

  @override
  State<SpeedTestScreen> createState() => _SpeedTestScreenState();
}

class _SpeedTestScreenState extends State<SpeedTestScreen> {
  static const _settle = Duration(seconds: 5);
  static const _measure = Duration(seconds: 25);

  // A game of its own: the player's saved games and record are not touched.
  final ProviderContainer _box = ProviderContainer(
    overrides: [
      storeProvider.overrideWithValue(_TrialStore()),
      feelProvider.overrideWithValue(const _Quiet()),
    ],
  );
  final FrameMeter _meter = FrameMeter();
  final Map<String, FrameResult?> _results = {};
  RaceSession? _session;
  LudoStage? _stage;
  Timer? _next;
  String _now = 'Loading the 3D board';
  bool _done = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _meter.start();
    _box.listen(ludoProvider, (_, session) {
      if (!mounted) return;
      setState(() => _session = session);
      _play();
    });
    _session = _box.read(ludoProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _box.read(ludoProvider.notifier).enter();
      _play();
    });
  }

  @override
  void dispose() {
    _next?.cancel();
    _meter.stop();
    _box.dispose();
    super.dispose();
  }

  /// Plays the person's turns, half a second after each is due.
  void _play() {
    final session = _session;
    if (session == null) return;
    final due =
        session.phase == RacePhase.over ||
        (session.personsTurn &&
            (session.phase == RacePhase.roll || session.movable.isNotEmpty));
    if (!due) return;
    _next?.cancel();
    _next = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      final game = _box.read(ludoProvider.notifier);
      final now = _session;
      if (now == null) return;
      if (now.phase == RacePhase.over) {
        game.begin(now.game.seats);
      } else if (now.phase == RacePhase.roll) {
        game.roll();
      } else if (now.movable.isNotEmpty) {
        game.pick(now.movable.first);
      }
    });
  }

  Future<void> _run(LudoStage stage) async {
    _stage = stage;
    for (final (name, full) in const [('full', true), ('light', false)]) {
      stage.quality(full: full);
      setState(() => _now = 'Testing $name quality');
      await Future<void>.delayed(_settle);
      if (!mounted) return;
      final rate = View.of(context).display.refreshRate;
      final held = stage.heldFrames;
      _meter.clear();
      await Future<void>.delayed(_measure);
      if (!mounted) return;
      final result = _meter.result(
        held: stage.heldFrames - held,
        screenRate: rate,
      );
      _results[name] = result;
      trialLog(
        'TRIAL3D result ${jsonEncode({'quality': name, ...?result?.toJson()})}',
      );
    }
    stage.quality(full: true);
    trialLog('TRIAL3D done');
    _remember();
    setState(() => _done = true);
  }

  /// The app's own memory, not the test's: this build has been measured.
  void _remember() => unawaited(
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(storeProvider).setText('trial3d.run', trialRun),
  );

  void _again() {
    final stage = _stage;
    if (stage == null) return;
    setState(() {
      _done = false;
      _results.clear();
    });
    unawaited(_run(stage));
  }

  @override
  Widget build(BuildContext context) => GameRoom(
    kind: GameKind.ludo,
    builder: (context) {
      final session = _session;
      return Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (session != null && !_failed)
              Ludo3D(
                session: session,
                active: _activeIn(session),
                onRoll: () {},
                onToken: (_) {},
                onReady: _run,
                onFailed: () {
                  trialLog('TRIAL3D done');
                  _remember();
                  setState(() => _failed = true);
                },
              ),
            SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  _Note(
                    child: Text(
                      _failed
                          ? 'This phone could not start 3D'
                          : _done
                          ? 'Speed test finished'
                          : _now,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const Spacer(),
                  if (_done || _failed) _report(context),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  static int? _activeIn(RaceSession session) => switch (session.phase) {
    RacePhase.over => null,
    RacePhase.rolling || RacePhase.moving => session.roller,
    RacePhase.roll || RacePhase.choose => session.game.turn,
  };

  Widget _report(BuildContext context) => _Note(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final MapEntry(key: name, value: r) in _results.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              r == null
                  ? '$name: not enough pictures to measure'
                  : '$name: ${r.fps3d.round()} pictures a second '
                        '(screen: ${r.screenRate.round()})',
            ),
          ),
        const SizedBox(height: 4),
        FilledButton(
          onPressed: () => context.go('/'),
          child: const Text('Play the app'),
        ),
        if (!_failed)
          TextButton(onPressed: _again, child: const Text('Test again')),
      ],
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: 320,
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
    decoration: BoxDecoration(
      color: const Color(0xCC1A0A05),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Room.brassOld),
    ),
    child: DefaultTextStyle.merge(
      style: Theme.of(context).textTheme.titleMedium,
      child: child,
    ),
  );
}

class _Quiet implements Feel {
  const _Quiet();

  @override
  void play(Sound sound, {double volume = 1}) {}
}

/// Remembers nothing after the test, and starts from the middle of a game so
/// that the board is full.
class _TrialStore implements Store {
  final Map<String, Object> _values = {};

  @override
  Map<String, dynamic>? json(String key) => key != 'ludo.game'
      ? null
      : {
          'seats': [
            Seat.person.index,
            Seat.computer.index,
            Seat.computer.index,
            Seat.computer.index,
          ],
          'tokens': [
            [18, 44, 3, -1],
            [9, 30, 21, -1],
            [6, 22, 40, -1],
            [4, 17, 35, -1],
          ],
          'turn': 0,
          'dice': null,
          'sixes': 0,
          'ranking': <int>[],
        };

  @override
  Future<void> setJson(String key, Map<String, dynamic> value) async {}

  @override
  String? text(String key) => _values[key] as String?;
  @override
  bool flag(String key, {bool orElse = false}) =>
      _values[key] as bool? ?? orElse;
  @override
  int number(String key) => _values[key] as int? ?? 0;
  @override
  List<String> list(String key) => _values[key] as List<String>? ?? const [];

  @override
  Future<void> setText(String key, String value) async => _values[key] = value;
  @override
  Future<void> setFlag(String key, bool value) async => _values[key] = value;
  @override
  Future<void> setList(String key, List<String> value) async =>
      _values[key] = value;
  @override
  Future<void> add(String key, [int by = 1]) async =>
      _values[key] = number(key) + by;
  @override
  Future<void> remove(String key) async => _values.remove(key);
}
