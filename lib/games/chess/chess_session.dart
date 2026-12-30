import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/settings.dart';
import '../../app/store.dart';
import '../../services/feel.dart';
import 'chess_ai.dart';
import 'chess_engine.dart';

@immutable
class ChessSetup {
  const ChessSetup({
    this.computer = true,
    this.white = true,
    this.level = ChessLevel.easy,
  });

  final bool computer;

  /// The person's side when playing the computer.
  final bool white;
  final ChessLevel level;

  ChessSetup copyWith({bool? computer, bool? white, ChessLevel? level}) =>
      ChessSetup(
        computer: computer ?? this.computer,
        white: white ?? this.white,
        level: level ?? this.level,
      );
}

@immutable
class ChessSession {
  const ChessSession({
    required this.setup,
    required this.game,
    this.selected,
    this.promoting,
    this.thinking = false,
    this.undos = freeUndos,
  });

  static const freeUndos = 1;
  static const undosPerAd = 3;

  final ChessSetup setup;
  final ChessGame game;
  final int? selected;

  /// A pawn that has reached the end and waits to hear what it becomes.
  final ChessMove? promoting;
  final bool thinking;
  final int undos;

  bool get personToMove =>
      game.result == null &&
      !thinking &&
      (!setup.computer || game.whiteToMove == setup.white);

  /// Squares to light up: where the chosen piece can go.
  Set<int> get targets => !personToMove || selected == null
      ? const {}
      : {
          for (final m in game.legal)
            if (m.from == selected) m.to,
        };

  /// How many moves one undo takes back, or 0 if there is nothing to undo.
  int get undoPlies {
    if (thinking) return 0;
    final n = game.moves.length;
    if (!setup.computer) return n > 0 ? 1 : 0;
    // Back to the person's previous turn.
    final plies = game.whiteToMove == setup.white ? 2 : 1;
    final first = setup.white ? 0 : 1;
    return n - plies >= first ? plies : 0;
  }

  /// [promoting] is dropped by every other change.
  ChessSession copyWith({
    ChessGame? game,
    int? Function()? selected,
    ChessMove? promoting,
    bool? thinking,
    int? undos,
  }) => ChessSession(
    setup: setup,
    game: game ?? this.game,
    selected: selected == null ? this.selected : selected(),
    promoting: promoting,
    thinking: thinking ?? this.thinking,
    undos: undos ?? this.undos,
  );
}

/// Where the computer thinks; tests replace it.
final chessBrainProvider = Provider<Future<int> Function(ChessQuestion)>(
  (ref) =>
      (question) => compute(chooseChessMove, question),
);

final chessProvider = NotifierProvider<ChessController, ChessSession?>(
  ChessController.new,
);

class ChessController extends Notifier<ChessSession?> {
  static const _key = 'chess.game';

  /// Goes up whenever a game is replaced, so late answers are ignored.
  int _round = 0;

  Store get _store => ref.read(storeProvider);
  Feel get _feel => ref.read(feelProvider);

  @override
  ChessSession? build() {
    final json = ref.read(storeProvider).json(_key);
    if (json == null) return null;
    try {
      final session = ChessSession(
        setup: ChessSetup(
          computer: json['computer'] as bool,
          white: json['white'] as bool,
          level: ChessLevel.values[json['level'] as int],
        ),
        game: ChessGame.replay([
          for (final m in json['moves'] as List) m as int,
        ]),
        undos: json['undos'] as int,
      );
      return session.game.result == null ? session : null;
    } on Object {
      return null;
    }
  }

  void _save() {
    final s = state;
    if (s == null || s.game.result != null) {
      unawaited(_store.remove(_key));
      return;
    }
    unawaited(
      _store.setJson(_key, {
        'computer': s.setup.computer,
        'white': s.setup.white,
        'level': s.setup.level.index,
        'moves': s.game.encode(),
        'undos': s.undos,
      }),
    );
  }

  void begin(ChessSetup setup) {
    _round++;
    state = ChessSession(setup: setup, game: ChessGame.start());
    _save();
    wake();
  }

  /// Lets the computer move if it is its turn, for example after resuming.
  void wake() {
    final s = state;
    if (s == null ||
        s.thinking ||
        s.game.result != null ||
        !s.setup.computer ||
        s.game.whiteToMove == s.setup.white) {
      return;
    }
    unawaited(_computerMove());
  }

  Future<void> _computerMove() async {
    final round = _round;
    final s = state!;
    state = s.copyWith(thinking: true, selected: () => null);
    final question = ChessQuestion(
      moves: s.game.encode(),
      level: s.setup.level,
      seed: Random().nextInt(1 << 30),
    );
    final results = await Future.wait<Object?>([
      ref.read(chessBrainProvider)(question),
      // A short pause, so a quick reply is still easy to follow.
      Future<void>.delayed(const Duration(milliseconds: 650)),
    ]);
    if (!ref.mounted || round != _round) return;
    state = state!.copyWith(thinking: false);
    _play(ChessMove(results.first! as int));
  }

  void _play(ChessMove move) {
    final before = state!;
    final game = before.game.play(move);
    state = before.copyWith(game: game, selected: () => null);
    final result = game.result;
    if (result != null) {
      _finish(before.setup, result);
    } else {
      _feel.play(
        before.game.board.squares[move.to] != 0 ? Sound.capture : Sound.place,
      );
    }
    _save();
    wake();
  }

  void _finish(ChessSetup setup, ChessResult result) {
    if (!setup.computer) {
      _feel.play(Sound.win);
      return;
    }
    final won =
        result == (setup.white ? ChessResult.whiteWins : ChessResult.blackWins);
    _feel.play(won || result.draw ? Sound.win : Sound.lose);
    unawaited(_store.add('chess.played'));
    if (won) unawaited(_store.add('chess.won'));
  }

  void tap(int square) {
    final s = state;
    if (s == null || !s.personToMove) return;
    if (s.targets.contains(square)) {
      final ways = [
        for (final m in s.game.legal)
          if (m.from == s.selected && m.to == square) m,
      ];
      if (ways.length == 1) return _play(ways.single);
      state = s.copyWith(promoting: ways.first);
      return;
    }
    final man = s.game.board.squares[square];
    final mine = man != 0 && man > 0 == s.game.whiteToMove;
    state = s.copyWith(
      selected: () => mine && square != s.selected ? square : null,
    );
  }

  /// The waiting pawn becomes this kind of piece.
  void promote(int kind) {
    final s = state;
    final move = s?.promoting;
    if (s == null || move == null || !s.personToMove) return;
    _play(ChessMove.of(move.from, move.to, kind));
  }

  bool get needsUndo {
    final s = state;
    return s != null &&
        s.setup.computer &&
        s.undos <= 0 &&
        !ref.read(settingsProvider).adFree;
  }

  void undo() {
    final s = state;
    if (s == null || s.undoPlies == 0 || needsUndo) return;
    final free = !s.setup.computer || ref.read(settingsProvider).adFree;
    _round++;
    state = s.copyWith(
      game: s.game.undo(s.undoPlies),
      selected: () => null,
      undos: free ? s.undos : s.undos - 1,
    );
    _feel.play(Sound.step);
    _save();
  }

  void addUndos() {
    final s = state;
    if (s == null) return;
    state = s.copyWith(undos: s.undos + ChessSession.undosPerAd);
    _save();
  }
}
