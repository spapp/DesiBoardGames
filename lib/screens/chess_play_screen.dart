import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/game_kind.dart';
import '../app/settings.dart';
import '../games/chess/chess_ai.dart';
import '../games/chess/chess_engine.dart';
import '../games/chess/chess_session.dart';
import '../l10n/l10n.dart';
import '../services/ads.dart';
import '../widgets/art.dart';
import '../widgets/board_theme.dart';
import '../widgets/chess_board.dart';
import '../widgets/common.dart';
import '../widgets/petals.dart';
import '../widgets/room.dart';
import '../widgets/scene_art.dart';

class ChessPlayScreen extends ConsumerStatefulWidget {
  const ChessPlayScreen({super.key});

  @override
  ConsumerState<ChessPlayScreen> createState() => _ChessPlayScreenState();
}

class _ChessPlayScreenState extends ConsumerState<ChessPlayScreen> {
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(chessProvider.notifier).wake();
    });
  }

  Future<void> _undo() async {
    final controller = ref.read(chessProvider.notifier);
    if (!controller.needsUndo) return controller.undo();
    final watch = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Hue.slateUp,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.words.undoAsk,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () => Navigator.pop(context, true),
                icon: const Icon(Icons.play_circle_outline_rounded),
                label: Text(context.words.undoWatch),
              ),
            ],
          ),
        ),
      ),
    );
    if (watch != true || !mounted) return;
    if (await watchAd(context, ref)) controller.addUndos();
  }

  Future<void> _afterMatch(VoidCallback then) async {
    if (_leaving) return;
    _leaving = true;
    await ref.read(adsProvider).afterMatch();
    _leaving = false;
    if (mounted) then();
  }

  Future<void> _restart(ChessSetup setup) async {
    if (await confirmRestart(context) && mounted) {
      ref.read(chessProvider.notifier).begin(setup);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(chessProvider);
    if (session == null) return const Scaffold();
    return GameRoom(
      kind: GameKind.chess,
      builder: (context) => _page(context, session),
    );
  }

  Widget _page(BuildContext context, ChessSession session) {
    final words = context.words;
    final sheet = ref.watch(sceneSpritesProvider).value?.chess;
    final game = session.game;
    final setup = session.setup;
    final over = game.result != null;
    // The player's own side is always the near one.
    final nearWhite = !setup.computer || setup.white;
    return Scaffold(
      appBar: AppBar(
        title: Text(words.chess),
        actions: [
          IconButton(
            tooltip: words.rules,
            onPressed: () => context.push('/chess/rules'),
            icon: const Icon(Icons.help_outline_rounded),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) {
                // Two rows of names, the words and the buttons around it.
                final width = min(
                  min(box.maxWidth, (box.maxHeight - 214) * ChessView.aspect),
                  760.0,
                ).clamp(260.0, 760.0);
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        SizedBox(
                          width: width,
                          child: Column(
                            children: [
                              _side(session, sheet, white: !nearWhite),
                              const SizedBox(height: 6),
                              ChessBoardView(
                                game: game,
                                sheet: sheet,
                                flipped: !nearWhite,
                                selected: session.selected,
                                targets: session.targets,
                                onSquare: ref.read(chessProvider.notifier).tap,
                              ),
                              const SizedBox(height: 2),
                              _side(session, sheet, white: nearWhite),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: over
                                ? _result(context, session)
                                : _controls(context, session, sheet),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (_celebrate(session)) const Positioned.fill(child: Petals()),
        ],
      ),
    );
  }

  Widget _side(ChessSession session, ui.Image? sheet, {required bool white}) {
    final words = context.words;
    final setup = session.setup;
    final color = white ? words.white : words.black;
    final level = switch (setup.level) {
      ChessLevel.easy => words.easy,
      ChessLevel.medium => words.medium,
      ChessLevel.hard => words.hard,
    };
    return _Side(
      name: !setup.computer
          ? color
          : (white == setup.white
                ? '$color · ${words.person}'
                : '${words.computer} · $level'),
      lit: session.game.result == null && session.game.whiteToMove == white,
      white: white,
      lost: session.game.lost(white: !white),
      ahead: _worth(session.game, white) - _worth(session.game, !white),
      sheet: sheet,
    );
  }

  static int _worth(ChessGame game, bool white) {
    const worth = [0, 1, 3, 3, 5, 9, 0];
    var sum = 0;
    for (final man in game.board.squares) {
      if (man != 0 && man > 0 == white) sum += worth[man.abs()];
    }
    return sum;
  }

  Widget _controls(
    BuildContext context,
    ChessSession session,
    ui.Image? sheet,
  ) {
    final words = context.words;
    final setup = session.setup;
    final adFree = ref.watch(settingsProvider.select((s) => s.adFree));
    final countUndos = setup.computer && !adFree;
    final turning = session.promoting != null;
    final status = turning
        ? words.promote
        : [
            if (session.game.check) words.check,
            if (setup.computer && !session.personToMove)
              words.thinking
            else if (session.game.whiteToMove)
              words.moveWhite
            else
              words.moveBlack,
          ].join(' ');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          liveRegion: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 30),
            child: Text(
              status,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: session.game.check && !turning
                    ? const Color(0xFFFF9C80)
                    : null,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (turning)
          _promotion(session, sheet)
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: ToolButton(
                  icon: Icons.undo_rounded,
                  label: words.undo,
                  badge: !countUndos
                      ? null
                      : (session.undos > 0 ? '${session.undos}' : '+'),
                  onPressed: session.undoPlies > 0 ? _undo : null,
                ),
              ),
              const SizedBox(width: 28),
              Flexible(
                child: ToolButton(
                  icon: Icons.refresh_rounded,
                  label: words.restart,
                  onPressed: session.game.moves.isEmpty
                      ? null
                      : () => _restart(setup),
                ),
              ),
            ],
          ),
      ],
    );
  }

  /// The four pieces a pawn can become.
  Widget _promotion(ChessSession session, ui.Image? sheet) {
    final side = session.game.whiteToMove ? 1 : -1;
    final names = context.words.pieces;
    return Row(
      children: [
        for (var kind = Man.queen; kind >= Man.knight; kind--)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Semantics(
                button: true,
                label: names[kind - 1],
                excludeSemantics: true,
                onTap: () => ref.read(chessProvider.notifier).promote(kind),
                child: Material(
                  key: ValueKey('promote-$kind'),
                  color: Room.ivory,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Room.brass, width: 2.5),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => ref.read(chessProvider.notifier).promote(kind),
                    child: SizedBox(
                      height: 72,
                      child: ChessManView(man: kind * side, sheet: sheet),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// A person won: against the computer, or either side between friends.
  bool _celebrate(ChessSession s) => switch (s.game.result) {
    ChessResult.whiteWins => !s.setup.computer || s.setup.white,
    ChessResult.blackWins => !s.setup.computer || !s.setup.white,
    _ => false,
  };

  Widget _result(BuildContext context, ChessSession session) {
    final words = context.words;
    final setup = session.setup;
    final result = session.game.result!;
    final (title, why) = switch (result) {
      ChessResult.whiteWins => (words.whiteWins, words.checkmate),
      ChessResult.blackWins => (words.blackWins, words.checkmate),
      ChessResult.stalemate => (words.draw, words.stalemate),
      ChessResult.repeated => (words.draw, words.drawWhy),
      ChessResult.fiftyMoves => (words.draw, words.drawFifty),
      ChessResult.tooFewPieces => (words.draw, words.drawFew),
    };
    return ResultPanel(
      title: !setup.computer || result.draw
          ? title
          : (_celebrate(session) ? words.youWin : words.youLose),
      detail: Text(
        why,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      onAgain: () =>
          _afterMatch(() => ref.read(chessProvider.notifier).begin(setup)),
      onHome: () => _afterMatch(() => context.go('/')),
      ink: roomInk(GameKind.chess),
    );
  }
}

/// A player's name with a lamp for the turn, and the pieces they have taken.
class _Side extends StatelessWidget {
  const _Side({
    required this.name,
    required this.lit,
    required this.white,
    required this.lost,
    required this.ahead,
    required this.sheet,
  });

  final String name;
  final bool lit;
  final bool white;

  /// The rival's lost pieces, the best first.
  final List<int> lost;

  /// How far ahead this side is, in pawns.
  final int ahead;
  final ui.Image? sheet;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 32,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          ExcludeSemantics(child: Lamp(lit: lit)),
          const SizedBox(width: 6),
          Flexible(
            flex: 3,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                name,
                maxLines: 1,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  height: 1.2,
                  fontWeight: lit ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: ExcludeSemantics(
              child: CustomPaint(
                size: Size.infinite,
                painter: _LootPainter(lost, white, sheet),
              ),
            ),
          ),
          if (ahead > 0)
            Text(
              ' +$ahead',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Room.brass,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
            ),
        ],
      ),
    ),
  );
}

/// Taken pieces side by side, closer together when there are many.
class _LootPainter extends CustomPainter {
  const _LootPainter(this.lost, this.byWhite, this.sheet);

  final List<int> lost;
  final bool byWhite;
  final ui.Image? sheet;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = this.sheet;
    if (sheet == null || lost.isEmpty) return;
    final step = min(18.0, (size.width - 12) / lost.length);
    var x = size.width - step * lost.length - 4;
    for (final kind in lost) {
      paintChessMan(
        canvas,
        sheet,
        byWhite ? -kind : kind,
        Offset(x + step / 2, size.height * 0.8),
        size.height * 6.4,
      );
      x += step;
    }
  }

  @override
  bool shouldRepaint(_LootPainter old) =>
      old.lost.length != lost.length || old.sheet != sheet;
}
