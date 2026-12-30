import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/game_kind.dart';
import '../games/carrom/carrom_engine.dart';
import '../games/carrom/carrom_physics.dart';
import '../games/carrom/carrom_session.dart';
import '../l10n/l10n.dart';
import '../services/ads.dart';
import '../services/feel.dart';
import '../widgets/art.dart';
import '../widgets/carrom_board.dart';
import '../widgets/common.dart';
import '../widgets/petals.dart';
import '../widgets/room.dart';
import '../widgets/scene_art.dart';

class CarromPlayScreen extends ConsumerStatefulWidget {
  const CarromPlayScreen({super.key});

  @override
  ConsumerState<CarromPlayScreen> createState() => _CarromPlayScreenState();
}

class _CarromPlayScreenState extends ConsumerState<CarromPlayScreen> {
  late final CarromController _controller = ref.read(carromProvider.notifier);
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.enter();
    });
  }

  @override
  void dispose() {
    // After this frame: a provider cannot change while widgets are removed.
    final controller = _controller;
    Future.microtask(controller.leave);
    super.dispose();
  }

  Future<void> _afterMatch(VoidCallback then) async {
    if (_leaving) return;
    _leaving = true;
    await ref.read(adsProvider).afterMatch();
    _leaving = false;
    if (mounted) then();
  }

  Future<void> _restart(CarromSetup setup) async {
    if (await confirmRestart(context) && mounted) _controller.begin(setup);
  }

  void _knock(double force, {bool cushion = false, bool pocket = false}) => ref
      .read(feelProvider)
      .play(
        pocket ? Sound.pocket : (cushion ? Sound.cushion : Sound.clack),
        volume: force,
      );

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(carromProvider);
    if (session == null) return const Scaffold();
    return GameRoom(
      kind: GameKind.carrom,
      builder: (context) => _page(context, session),
    );
  }

  Widget _page(BuildContext context, CarromSession session) {
    final words = context.words;
    final sheet = ref.watch(sceneSpritesProvider).value?.carrom;
    // The side at the near edge: the player, or whoever strikes now.
    final near = session.flipped ? 1 : 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(words['carrom']),
        actions: [
          if (!session.over)
            IconButton(
              tooltip: words.restart,
              onPressed: session.game.strikes == 0
                  ? null
                  : () => _restart(session.setup),
              icon: const Icon(Icons.refresh_rounded),
            ),
          IconButton(
            tooltip: words.rules,
            onPressed: () => context.push('/carrom/rules'),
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
                final keep = session.over ? 250.0 : 194.0;
                final width = min(
                  min(box.maxWidth, (box.maxHeight - keep) * CarromView.aspect),
                  780.0,
                ).clamp(250.0, 780.0);
                return SingleChildScrollView(
                  // Pulling back must never scroll the page.
                  physics: session.over
                      ? null
                      : const NeverScrollableScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        SizedBox(
                          width: width,
                          child: Column(
                            children: [
                              _Side(
                                session: session,
                                side: 1 - near,
                                sheet: sheet,
                              ),
                              const SizedBox(height: 4),
                              CarromBoardView(
                                session: session,
                                aim: _controller.aim,
                                sheet: sheet,
                                onPull: _controller.pull,
                                onRelease: _controller.release,
                                onCancel: _controller.cancel,
                                onKnock: _knock,
                              ),
                              const SizedBox(height: 4),
                              _Side(session: session, side: near, sheet: sheet),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: session.over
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
          if (session.over && _celebrate(session))
            const Positioned.fill(child: Petals()),
        ],
      ),
    );
  }

  Widget _controls(
    BuildContext context,
    CarromSession session,
    ui.Image? sheet,
  ) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Semantics(
        liveRegion: true,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          child: Text(
            _message(context, session),
            textAlign: TextAlign.center,
            maxLines: 2,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(height: 1.25),
          ),
        ),
      ),
      StrikerSlider(
        aim: _controller.aim,
        sheet: sheet,
        flipped: session.flipped,
        label: context.words['crSlide'],
        onSlide: session.personsTurn ? _controller.slide : null,
      ),
    ],
  );

  /// What the last strike led to, or how to play.
  String _message(BuildContext context, CarromSession s) {
    final words = context.words;
    final g = s.game;
    if (!s.still) return '';
    final event = switch (g.event) {
      CarromEvent.good => words['crGood'],
      CarromEvent.gaveCoin => words['crGave'],
      CarromEvent.queen => words['crQueen'],
      CarromEvent.covered => words['crCovered'],
      CarromEvent.queenBack => words['crQueenBack'],
      CarromEvent.foul =>
        words[g.mode == CarromMode.points ? 'crFoulPoints' : 'crFoul'],
      CarromEvent.tooSoon => words['crSoon'],
      _ => null,
    };
    if (event != null) return event;
    if (!s.personsTurn) return words.thinking;
    if (g.strikes < 4) return words['crHow'];
    return words['crYour'].replaceAll('{a}', _nameOf(words, s, g.turn));
  }

  bool _celebrate(CarromSession s) =>
      s.game.winner != CarromGame.drawn &&
      (!s.setup.computer || s.game.winner == 0);

  Widget _result(BuildContext context, CarromSession session) {
    final words = context.words;
    final g = session.game;
    final title = g.winner == CarromGame.drawn
        ? words.draw
        : session.setup.computer
        ? (g.winner == 0 ? words.youWin : words.youLose)
        : words['crWins'].replaceAll('{a}', _nameOf(words, session, g.winner));
    return ResultPanel(
      title: title,
      detail: Text(
        g.mode == CarromMode.points
            ? '${g.points[0]} : ${g.points[1]}'
            : words['crBy'].replaceAll(
                '{n}',
                '${g.winner == CarromGame.drawn ? 0 : g.points[g.winner]}',
              ),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyLarge,
      ),
      onAgain: () => _afterMatch(_controller.again),
      onHome: () => _afterMatch(() => context.go('/')),
      ink: roomInk(GameKind.carrom),
    );
  }
}

String _nameOf(Words words, CarromSession s, int side) => s.setup.computer
    ? (side == 0 ? words.person : words.computer)
    : '${words.person} ${side + 1}';

/// A player: lamp, name, and the coins still to pocket or the points.
class _Side extends StatelessWidget {
  const _Side({required this.session, required this.side, required this.sheet});

  final CarromSession session;
  final int side;
  final ui.Image? sheet;

  @override
  Widget build(BuildContext context) {
    final words = context.words;
    final g = session.game;
    final lit = !session.over && g.turn == side;
    final text = Theme.of(context).textTheme;
    final points = g.mode == CarromMode.points;
    final name = _nameOf(words, session, side);
    final score = points ? '${g.points[side]}' : '${g.left(side)}';
    return Semantics(
      label: '$name, $score',
      excludeSemantics: true,
      child: SizedBox(
        height: 34,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Lamp(lit: lit),
              const SizedBox(width: 6),
              Flexible(
                flex: 3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    name,
                    maxLines: 1,
                    style: text.bodyLarge?.copyWith(
                      height: 1.2,
                      fontWeight: lit ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 6,
                child: points
                    ? _Points(points: g.points[side])
                    : CustomPaint(
                        size: Size.infinite,
                        painter: _CoinsPainter(
                          white: g.isWhite(side),
                          left: g.left(side),
                          sheet: sheet,
                        ),
                      ),
              ),
              if (g.queenOf == side)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Opacity(
                    opacity: g.covered ? 1 : 0.55,
                    child: SizedBox.square(
                      dimension: 26,
                      child: CarromPieceView(piece: Piece.queen, sheet: sheet),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How far a side is on its way to 120.
class _Points extends StatelessWidget {
  const _Points({required this.points});

  final int points;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: (points / CarromGame.goal).clamp(0.0, 1.0)),
            duration: const Duration(milliseconds: 500),
            builder: (context, v, _) => LinearProgressIndicator(
              value: v,
              minHeight: 11,
              backgroundColor: const Color(0x66200604),
              color: Room.brass,
            ),
          ),
        ),
      ),
      const SizedBox(width: 10),
      Text(
        '$points / ${CarromGame.goal}',
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(color: Room.brass, height: 1.2),
      ),
    ],
  );
}

/// Nine coins in a row; the pocketed ones are only a shade.
class _CoinsPainter extends CustomPainter {
  const _CoinsPainter({
    required this.white,
    required this.left,
    required this.sheet,
  });

  final bool white;
  final int left;
  final ui.Image? sheet;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = this.sheet;
    if (sheet == null) return;
    final step = min(24.0, size.width / 9);
    final wide = min(20.0, step * 0.88);
    for (var i = 0; i < 9; i++) {
      final at = Offset(
        size.width - step * (8 - i) - step / 2,
        size.height / 2,
      );
      if (i < 9 - left) {
        canvas.drawCircle(at, wide * 0.42, pen(const Color(0x59FFF4DC), 1.6));
      } else {
        paintCarromPiece(canvas, sheet, white ? 0 : 9, at, wide);
      }
    }
  }

  @override
  bool shouldRepaint(_CoinsPainter old) =>
      old.left != left || old.white != white || old.sheet != sheet;
}
