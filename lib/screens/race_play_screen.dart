import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/game_kind.dart';
import '../app/settings.dart';
import '../games/race/dice.dart';
import '../games/race/race.dart';
import '../games/race/race_games.dart';
import '../games/race/race_session.dart';
import '../l10n/l10n.dart';
import '../services/ads.dart';
import '../trial3d/ludo_3d.dart';
import '../trial3d/trial.dart';
import '../widgets/art.dart';
import '../widgets/board_theme.dart';
import '../widgets/common.dart';
import '../widgets/ludo_board.dart';
import '../widgets/pachisi_board.dart';
import '../widgets/petals.dart';
import '../widgets/pieces.dart';
import '../widgets/room.dart';
import '../widgets/snakes_board.dart';
import 'race_setup_screen.dart';

class RacePlayScreen extends ConsumerStatefulWidget {
  const RacePlayScreen({super.key, required this.kind});

  /// Ludo, Pachisi or Snakes & Ladders.
  final GameKind kind;

  @override
  ConsumerState<RacePlayScreen> createState() => _RacePlayScreenState();
}

class _RacePlayScreenState extends ConsumerState<RacePlayScreen> {
  late final RaceController _controller = ref.race(widget.kind);
  late BoardLook _look;
  bool _leaving = false;

  /// Only a trial build starts with the 3D table; see `trial3d`.
  late bool _in3d = trial3d && widget.kind == GameKind.ludo;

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

  Future<void> _restart(List<Seat> seats) async {
    if (await confirmRestart(context) && mounted) _controller.begin(seats);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watchRace(widget.kind);
    _look = ref.watch(settingsProvider.select((s) => s.board));
    if (session == null) return const Scaffold();
    return GameRoom(
      kind: widget.kind,
      builder: (context) => _page(context, session),
    );
  }

  Widget _page(BuildContext context, RaceSession session) {
    final kind = widget.kind;
    final words = context.words;
    final game = session.game;
    final busy =
        session.phase == RacePhase.rolling || session.phase == RacePhase.moving;
    final active = busy ? session.roller : game.turn;
    final marked = session.phase == RacePhase.over ? null : active;

    return Scaffold(
      appBar: AppBar(
        title: Text(kind.title(words)),
        actions: [
          if (trial3d && kind == GameKind.ludo)
            IconButton(
              tooltip: _in3d ? '2D' : '3D',
              onPressed: () => setState(() => _in3d = !_in3d),
              icon: Icon(
                _in3d ? Icons.grid_on_rounded : Icons.view_in_ar_rounded,
              ),
            ),
          if (session.phase != RacePhase.over)
            IconButton(
              tooltip: words.restart,
              onPressed: () => _restart(game.seats),
              icon: const Icon(Icons.refresh_rounded),
            ),
          IconButton(
            tooltip: words.rules,
            onPressed: () => context.push('/${kind.name}/rules'),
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
                if (_in3d) return _table3d(context, session, active);
                if (roomInk(kind) != null) {
                  return _table(context, session, box, active);
                }
                final width = min(
                  min(box.maxWidth - 16, box.maxHeight - 230),
                  680.0,
                ).clamp(240.0, 680.0);
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        SizedBox(width: width, child: _board(session, marked)),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: session.phase == RacePhase.over
                                ? _result(context, session)
                                : _Turn(
                                    session: session,
                                    active: active,
                                    onRoll: _controller.roll,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (session.phase == RacePhase.over &&
              game.seats[game.ranking.first] == Seat.person)
            const Positioned.fill(child: Petals()),
        ],
      ),
    );
  }

  Widget _board(RaceSession session, int? marked) {
    final seats = session.game.seats;
    final walking = session.phase == RacePhase.moving;
    return switch (widget.kind) {
      GameKind.pachisi => PachisiBoardView(
        look: _look,
        seats: seats,
        tokens: session.shown,
        turn: marked,
        movable: session.movable,
        onToken: _controller.pick,
        walking: walking,
      ),
      GameKind.snakes => SnakesBoardView(
        seats: seats,
        tokens: session.shown,
        turn: marked,
        movable: session.movable,
        onToken: _controller.pick,
        walking: walking,
      ),
      _ => LudoBoardView(
        seats: seats,
        tokens: session.shown,
        turn: marked,
        movable: session.movable,
        onToken: _controller.pick,
        walking: walking,
      ),
    };
  }

  /// The trial: the same game, words and seats round a 3D table.
  Widget _table3d(BuildContext context, RaceSession session, int active) {
    final words = context.words;
    final over = session.phase == RacePhase.over;
    final seats = session.game.seats;
    Widget seat(int player, {bool atEnd = false}) => Expanded(
      child: seats[player] == Seat.off
          ? const SizedBox(height: 30)
          : LampSeat(
              player: player,
              name:
                  '${colorNames(words)[player]} · '
                  '${seats[player] == Seat.person ? words.person : words.computer}',
              lit: !over && player == active,
              ink: Room.ivory,
              atEnd: atEnd,
            ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        Ludo3D(
          session: session,
          active: over ? null : active,
          onRoll: _controller.roll,
          onToken: _controller.pick,
          onFailed: () => setState(() => _in3d = false),
        ),
        Positioned(
          left: 12,
          right: 12,
          top: garlandHeight(context, widget.kind),
          child: Column(
            children: [
              Row(children: [seat(0), seat(1, atEnd: true)]),
              if (!over) _Message(session: session, active: active),
            ],
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 8,
          child: over
              ? Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 460),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xE61A0A05),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: _result(context, session),
                  ),
                )
              : Row(children: [seat(3), seat(2, atEnd: true)]),
        ),
      ],
    );
  }

  /// The game on its table: a lamp at every seat, the board between them, and
  /// the brass plate below.
  Widget _table(
    BuildContext context,
    RaceSession session,
    BoxConstraints box,
    int active,
  ) {
    final words = context.words;
    final ink = roomInk(widget.kind)!;
    final over = session.phase == RacePhase.over;
    final garland = garlandHeight(context, widget.kind);
    final plate = box.maxHeight < 560 ? 104.0 : 132.0;
    // Lamps, two lines of text, the plate and the gaps between them.
    final rest = garland + 60 + 52 + plate + 24;
    final width = min(
      min(box.maxWidth - 16, box.maxHeight - rest),
      680.0,
    ).clamp(240.0, 680.0);
    final seats = session.game.seats;
    Widget seat(int player, {bool atEnd = false}) => Expanded(
      child: seats[player] == Seat.off
          ? const SizedBox(height: 30)
          : LampSeat(
              player: player,
              name:
                  '${colorNames(words)[player]} · '
                  '${seats[player] == Seat.person ? words.person : words.computer}',
              lit: !over && player == active,
              ink: ink,
              atEnd: atEnd,
            ),
    );
    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: box.maxHeight),
        child: Padding(
          padding: EdgeInsets.only(top: garland, bottom: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              SizedBox(
                width: width,
                child: Column(
                  children: [
                    Row(children: [seat(0), seat(1, atEnd: true)]),
                    const SizedBox(height: 4),
                    _board(session, over ? null : active),
                    const SizedBox(height: 6),
                    Row(children: [seat(3), seat(2, atEnd: true)]),
                  ],
                ),
              ),
              if (over)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: _result(context, session),
                  ),
                )
              else
                _Throw(
                  session: session,
                  active: active,
                  plate: plate,
                  onRoll: _controller.roll,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _result(BuildContext context, RaceSession session) {
    final words = context.words;
    final game = session.game;
    final names = colorNames(words);
    final first = game.ranking.first;
    final people = game.seats.where((s) => s == Seat.person).length;
    return ResultPanel(
      title: people == 1 && game.seats[first] == Seat.person
          ? words.youWin
          : words.gameOver,
      detail: Wrap(
        alignment: WrapAlignment.center,
        spacing: 16,
        runSpacing: 4,
        children: [
          for (final (i, p) in game.ranking.indexed)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox.square(
                  dimension: 30,
                  child: CustomPaint(painter: PawnPainter(p)),
                ),
                const SizedBox(width: 4),
                Text(
                  '${i + 1}. ${names[p]}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
        ],
      ),
      onAgain: () => _afterMatch(() => _controller.begin(game.seats)),
      onHome: () => _afterMatch(() => context.go('/')),
      ink: roomInk(widget.kind),
    );
  }
}

/// What to do now, and the brass plate to throw the dice on.
class _Throw extends StatelessWidget {
  const _Throw({
    required this.session,
    required this.active,
    required this.plate,
    required this.onRoll,
  });

  final RaceSession session;
  final int active;
  final double plate;
  final VoidCallback onRoll;

  @override
  Widget build(BuildContext context) {
    final canRoll = session.phase == RacePhase.roll && session.personsTurn;
    final rolling =
        session.phase == RacePhase.rolling && session.note == RaceEvent.none;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Message(session: session, active: active),
        Thali(
          size: plate,
          label: context.words.rollNow,
          onTap: canRoll ? onRoll : null,
          child: SizedBox.square(
            dimension: plate * 0.38,
            child: DieView(face: session.face, rolling: rolling),
          ),
        ),
      ],
    );
  }
}

/// What to do now, or what just happened, read aloud as it changes.
class _Message extends StatelessWidget {
  const _Message({required this.session, required this.active});

  final RaceSession session;
  final int active;

  @override
  Widget build(BuildContext context) {
    final words = context.words;
    final text = Theme.of(context).textTheme;
    final canRoll = session.phase == RacePhase.roll && session.personsTurn;
    final message = switch (session.note) {
      RaceEvent.threeSixes => words.threeSixes,
      RaceEvent.noMove => words.noMove,
      _ when session.ride == RaceEvent.snake => words.onSnake,
      _ when session.ride == RaceEvent.ladder => words.onLadder,
      _ when canRoll && session.bonus => '${words.extraTurn} ${words.rollNow}',
      _ when canRoll => words.rollNow,
      _ when session.movable.length > 1 => words.pickToken,
      _ => '',
    };
    // Two lines are kept free, so the board never jumps.
    return Semantics(
      liveRegion: true,
      label: colorNames(words)[active],
      child: Container(
        constraints: const BoxConstraints(minHeight: 52, maxWidth: 460),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.center,
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: MediaQuery.sizeOf(context).width < 360
              ? text.titleMedium
              : text.titleLarge,
        ),
      ),
    );
  }
}

/// The first design's turn row. Only Pachisi still uses it, until it gets its
/// own room.
class _Turn extends StatelessWidget {
  const _Turn({
    required this.session,
    required this.active,
    required this.onRoll,
  });

  final RaceSession session;
  final int active;
  final VoidCallback onRoll;

  @override
  Widget build(BuildContext context) {
    final words = context.words;
    final text = Theme.of(context).textTheme;
    final computer = session.game.seats[active] == Seat.computer;
    final prompt = words.throwNow;
    final rolling =
        session.phase == RacePhase.rolling && session.note == RaceEvent.none;
    final canRoll = session.phase == RacePhase.roll && !computer;
    final message = switch (session.note) {
      RaceEvent.threeSixes => words.threeSixes,
      RaceEvent.noMove => words.noMove,
      _ when canRoll && session.bonus => '${words.extraTurn} $prompt',
      _ when canRoll => prompt,
      _ when session.movable.length > 1 => words.pickToken,
      _ => '',
    };
    final name =
        '${colorNames(words)[active]} · '
        '${computer ? words.computer : words.person}';
    return Row(
      children: [
        Semantics(
          button: canRoll,
          label: prompt,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: canRoll ? onRoll : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: ludoColors[active],
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: canRoll ? Hue.chalk : ludoColors[active],
                  width: 3,
                ),
              ),
              child: SizedBox(
                width: 96,
                height: 72,
                child: CowriesView(value: session.face, rolling: rolling),
              ),
            ),
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                // The value of the shells, once they have landed.
                !rolling && !canRoll ? '$name · ${session.face}' : name,
                style: text.bodyLarge?.copyWith(color: Hue.chalkDim),
              ),
              // Two lines are kept free, so the board never jumps.
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 54),
                child: Text(
                  message,
                  style: MediaQuery.sizeOf(context).width < 360
                      ? text.titleMedium
                      : text.titleLarge,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The dice. While rolling it shows quick faces, then stops on [face].
class DieView extends StatefulWidget {
  const DieView({super.key, required this.face, required this.rolling});

  final int face;
  final bool rolling;

  @override
  State<DieView> createState() => _DieViewState();
}

class _DieViewState extends State<DieView> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    value: 1,
  );

  @override
  void didUpdateWidget(DieView old) {
    super.didUpdateWidget(old);
    if (widget.rolling &&
        !old.rolling &&
        !MediaQuery.disableAnimationsOf(context)) {
      _spin.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _spin,
      builder: (context, _) {
        final t = _spin.value;
        // The face is decided before the throw; the tumbling only leads to it.
        final face = t >= 0.8
            ? widget.face
            : (widget.face + (t * 13).floor()) % 6 + 1;
        final left = 1 - Curves.easeOutCubic.transform(t);
        final bounce = sin(t * pi * 2.5).abs() * (1 - t);
        return LayoutBuilder(
          builder: (context, box) => Transform.translate(
            offset: Offset(-box.maxWidth * 1.3 * left, -box.maxWidth * bounce),
            child: Transform.rotate(
              angle: 0.12 + left * 7,
              child: Transform.scale(
                scale: 1 + 0.22 * bounce,
                child: CustomPaint(
                  size: box.biggest,
                  painter: DiePainter(face),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Six cowries. While thrown they tumble, then settle on [value].
class CowriesView extends StatefulWidget {
  const CowriesView({super.key, required this.value, required this.rolling});

  final int value;
  final bool rolling;

  @override
  State<CowriesView> createState() => _CowriesViewState();
}

class _CowriesViewState extends State<CowriesView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _toss = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );

  // Resting angle of each shell, so they look dropped rather than lined up.
  static const _angles = [-0.5, 0.3, 0.9, 0.6, -0.8, -0.2];
  // The order in which shells turn mouth up.
  static const _order = [2, 0, 4, 1, 5, 3];

  @override
  void didUpdateWidget(CowriesView old) {
    super.didUpdateWidget(old);
    if (widget.rolling && !old.rolling) _toss.forward(from: 0);
  }

  @override
  void dispose() {
    _toss.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final up = Cowries.mouthsUp(widget.value);
    return AnimatedBuilder(
      animation: _toss,
      builder: (context, _) {
        final t = _toss.value;
        final left = 1 - Curves.easeOutCubic.transform(t);
        return Column(
          children: [
            for (var row = 0; row < 2; row++)
              Expanded(
                child: Row(
                  children: [
                    for (var i = row * 3; i < row * 3 + 3; i++)
                      Expanded(
                        child: Transform.translate(
                          offset: Offset(0, -14 * sin(pi * t)),
                          child: Transform.rotate(
                            angle: _angles[i] + left * pi * (i.isEven ? 3 : -3),
                            child: SizedBox.expand(
                              child: CustomPaint(
                                painter: CowriePainter(
                                  up: t < 0.8
                                      ? ((t * 10).floor() + i).isEven
                                      : _order[i] < up,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
