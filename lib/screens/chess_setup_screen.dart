import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/game_kind.dart';
import '../games/chess/chess_ai.dart';
import '../games/chess/chess_engine.dart';
import '../games/chess/chess_session.dart';
import '../l10n/l10n.dart';
import '../widgets/chess_board.dart';
import '../widgets/common.dart';
import '../widgets/room.dart';
import '../widgets/scene_art.dart';

class ChessSetupScreen extends ConsumerStatefulWidget {
  const ChessSetupScreen({super.key});

  @override
  ConsumerState<ChessSetupScreen> createState() => _ChessSetupScreenState();
}

class _ChessSetupScreenState extends ConsumerState<ChessSetupScreen> {
  late ChessSetup _setup = ref.read(chessProvider)?.setup ?? const ChessSetup();

  @override
  Widget build(BuildContext context) =>
      GameRoom(kind: GameKind.chess, builder: _page);

  Widget _page(BuildContext context) {
    final words = context.words;
    final sheet = ref.watch(sceneSpritesProvider).value?.chess;
    return Scaffold(
      appBar: AppBar(title: Text(words.chess)),
      body: PageBody(
        bottom: FilledButton(
          onPressed: () {
            ref.read(chessProvider.notifier).begin(_setup);
            context.pushReplacement('/chess/play');
          },
          child: Text(words.start),
        ),
        children: [
          const SizedBox(height: 8),
          Choice<bool>(
            title: words.opponent,
            value: _setup.computer,
            options: {
              true: (words.computer, null),
              false: (words.friend, null),
            },
            onChanged: (v) =>
                setState(() => _setup = _setup.copyWith(computer: v)),
          ),
          if (_setup.computer) ...[
            Choice<bool>(
              title: words.playAs,
              value: _setup.white,
              options: {
                true: (words.white, ChessManView(man: Man.king, sheet: sheet)),
                false: (
                  words.black,
                  ChessManView(man: -Man.king, sheet: sheet),
                ),
              },
              onChanged: (v) =>
                  setState(() => _setup = _setup.copyWith(white: v)),
            ),
            Choice<ChessLevel>(
              title: words.level,
              value: _setup.level,
              options: {
                ChessLevel.easy: (words.easy, null),
                ChessLevel.medium: (words.medium, null),
                ChessLevel.hard: (words.hard, null),
              },
              onChanged: (v) =>
                  setState(() => _setup = _setup.copyWith(level: v)),
            ),
          ],
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: () => context.push('/chess/rules'),
              child: Text(words.rules),
            ),
          ),
        ],
      ),
    );
  }
}
