import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/game_kind.dart';
import '../games/chess/chess_engine.dart';
import '../l10n/l10n.dart';
import '../games/carrom/carrom_physics.dart';
import '../widgets/carrom_board.dart';
import '../widgets/chess_board.dart';
import '../widgets/common.dart';
import '../widgets/pieces.dart';
import '../widgets/room.dart';
import '../widgets/scene_art.dart';

/// The rules of every game but Business, which has a book of its own.
class RulesScreen extends ConsumerWidget {
  const RulesScreen({super.key, required this.kind});

  final GameKind kind;

  /// The piece beside each rule of chess.
  static const _men = [
    Man.king,
    Man.pawn,
    Man.knight,
    Man.bishop,
    Man.rook,
    -Man.pawn,
    Man.queen,
    -Man.king,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final words = context.words;
    final chess = kind == GameKind.chess;
    final sprites = ref.watch(sceneSpritesProvider).value;
    final rules = kind.rules(words);
    return GameRoom(
      kind: kind,
      builder: (context) => Scaffold(
        appBar: AppBar(title: Text('${kind.title(words)} · ${words.rules}')),
        body: PageBody(
          children: [
            SizedBox(height: garlandHeight(context, kind)),
            for (final (i, rule) in rules.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox.square(
                      dimension: 28,
                      child: chess
                          ? ChessManView(
                              man: _men[i % 8],
                              sheet: sprites?.chess,
                            )
                          : kind == GameKind.carrom
                          ? CarromPieceView(
                              piece: const [
                                Piece.striker,
                                0,
                                9,
                                Piece.queen,
                              ][i % 4],
                              sheet: sprites?.carrom,
                            )
                          : CustomPaint(painter: PawnPainter(i % 4)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        rule,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
