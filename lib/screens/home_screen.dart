import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app/game_kind.dart';
import '../games/business/business_session.dart';
import '../games/carrom/carrom_session.dart';
import '../games/chess/chess_session.dart';
import '../games/race/race_games.dart';
import '../games/race/race_session.dart';
import '../l10n/l10n.dart';
import '../widgets/art.dart';
import '../widgets/brass.dart';
import '../widgets/business_board.dart';
import '../widgets/scene_art.dart';
import 'intro.dart';

/// The game room: one lit table at a time. Swipe to the next, press Play.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  /// The owner's order.
  static const games = [
    GameKind.chess,
    GameKind.ludo,
    GameKind.snakes,
    GameKind.carrom,
    GameKind.business,
    GameKind.pachisi,
  ];

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with TickerProviderStateMixin {
  final PageController _pages = PageController();

  /// The table rises into place once the opening picture is gone.
  late final AnimationController _arrive = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// The table comes closer as its game opens.
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  int _shown = 0;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  double get _page => _pages.hasClients && _pages.position.haveDimensions
      ? _pages.page ?? 0
      : _shown.toDouble();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ref.read(introProvider)) return;
    _begin();
  }

  void _begin() {
    if (_arrive.isAnimating || _arrive.value == 1) return;
    if (_still) {
      _arrive.value = 1;
    } else {
      unawaited(_arrive.forward());
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _arrive.dispose();
    _enter.dispose();
    super.dispose();
  }

  void _turn(int to) {
    if (to < 0 || to >= HomeScreen.games.length) return;
    if (_still) return _pages.jumpToPage(to);
    unawaited(
      _pages.animateToPage(
        to,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
      ),
    );
  }

  Future<void> _open(String path) async {
    if (_enter.isAnimating) return;
    if (!_still) await _enter.forward(from: 0);
    if (!mounted) return;
    unawaited(context.push(path));
    // Back to its place while the game covers it.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (mounted) _enter.value = 0;
  }

  /// A saved game is waiting.
  bool _waiting(GameKind kind) {
    switch (kind) {
      case GameKind.chess:
        final chess = ref.watch(chessProvider);
        return chess != null && chess.game.result == null;
      case GameKind.business:
        final business = ref.watch(businessProvider);
        return business != null && !business.over;
      case GameKind.carrom:
        final carrom = ref.watch(carromProvider);
        return carrom != null && !carrom.over;
      default:
        final race = ref.watchRace(kind);
        return race != null && race.phase != RacePhase.over;
    }
  }

  (Color, Color) _air() {
    final page = _page.clamp(0.0, HomeScreen.games.length - 1.0);
    final left = roomAir(HomeScreen.games[page.floor()]);
    final right = roomAir(HomeScreen.games[page.ceil()]);
    final t = page - page.floor();
    return (
      Color.lerp(left.$1, right.$1, t)!,
      Color.lerp(left.$2, right.$2, t)!,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(introProvider, (_, showing) {
      if (!showing) _begin();
    });
    final sprites = ref.watch(sceneSpritesProvider).value;
    return Scaffold(
      backgroundColor: roomAir(HomeScreen.games[_shown]).$2,
      body: SceneClock(
        builder: (context, time) => Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: RoomAir(air: _air, turning: _pages),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(painter: Sparks(time: time)),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, box) {
                  final wide = box.maxWidth > box.maxHeight * 1.1;
                  final tables = _Tables(
                    pages: _pages,
                    page: () => _page,
                    time: time,
                    arrive: _arrive,
                    enter: _enter,
                    sprites: sprites,
                    onPage: (i) => setState(() => _shown = i),
                    onTap: () => _play(HomeScreen.games[_shown]),
                  );
                  final panel = _panel(context, small: box.maxHeight < 600);
                  if (wide) {
                    return Row(
                      children: [
                        Expanded(flex: 6, child: tables),
                        Expanded(
                          flex: 5,
                          child: Column(
                            children: [
                              _bar(context),
                              Expanded(
                                child: Center(
                                  child: SingleChildScrollView(child: panel),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      _bar(context),
                      Expanded(child: tables),
                      // Very large letters scroll instead of hiding the table.
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: box.maxHeight * 0.58,
                        ),
                        child: SingleChildScrollView(child: panel),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _play(GameKind kind) {
    final waiting = switch (kind) {
      GameKind.chess =>
        ref.read(chessProvider)?.game.result == null &&
            ref.read(chessProvider) != null,
      GameKind.business => !(ref.read(businessProvider)?.over ?? true),
      GameKind.carrom => !(ref.read(carromProvider)?.over ?? true),
      _ => (ref.readRace(kind)?.phase ?? RacePhase.over) != RacePhase.over,
    };
    unawaited(_open(waiting ? '/${kind.name}/play' : '/${kind.name}'));
  }

  Widget _bar(BuildContext context) {
    final words = context.words;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          RoundButton(
            icon: Icons.palette_outlined,
            label: words.boards,
            onPressed: () => context.push('/boards'),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: GoldText(
                  words.appName,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
          ),
          RoundButton(
            icon: Icons.settings_outlined,
            label: words.settings,
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
    );
  }

  Widget _panel(BuildContext context, {required bool small}) {
    final words = context.words;
    final text = Theme.of(context).textTheme;
    final kind = HomeScreen.games[_shown];
    final waiting = _waiting(kind);
    final line = switch (kind) {
      GameKind.chess => words.chessLine,
      GameKind.business => words.businessLine,
      GameKind.carrom => words['carromLine'],
      GameKind.ludo => words.ludoLine,
      GameKind.snakes => words.snakesLine,
      GameKind.pachisi => words.pachisiLine,
    };
    final last = HomeScreen.games.length - 1;
    Widget arrow(int step, IconData icon) {
      final to = _shown + step;
      final there = to >= 0 && to <= last;
      return Visibility(
        visible: there,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: RoundButton(
          icon: icon,
          label: there ? HomeScreen.games[to].title(words) : '',
          onPressed: () => _turn(to),
        ),
      );
    }

    return FadeTransition(
      opacity: CurvedAnimation(
        parent: _arrive,
        curve: const Interval(0.35, 1, curve: Curves.easeOut),
      ),
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _arrive,
            curve: const Interval(0.25, 1, curve: Curves.easeOutCubic),
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSwitcher(
                    duration: _still
                        ? Duration.zero
                        : const Duration(milliseconds: 260),
                    child: Column(
                      key: ValueKey(kind),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            kind.title(words),
                            maxLines: 1,
                            style: text.headlineLarge?.copyWith(
                              color: Room.ivory,
                              fontSize: small ? 30 : 38,
                              shadows: const [
                                Shadow(
                                  color: Color(0x99000000),
                                  offset: Offset(0, 3),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          line,
                          textAlign: TextAlign.center,
                          style: text.bodyLarge?.copyWith(
                            color: const Color(0xFFF3DDB5),
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: small ? 8 : 14),
                  Row(
                    children: [
                      arrow(-1, Icons.chevron_left_rounded),
                      const SizedBox(width: 12),
                      Expanded(
                        child: BrassButton(
                          label: waiting ? words.resume : words.play,
                          onPressed: () => _play(kind),
                        ),
                      ),
                      const SizedBox(width: 12),
                      arrow(1, Icons.chevron_right_rounded),
                    ],
                  ),
                  SizedBox(height: small ? 0 : 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (waiting)
                        Flexible(
                          child: TextButton(
                            onPressed: () => context.push('/${kind.name}'),
                            child: Text(words.newGame),
                          ),
                        ),
                      Flexible(
                        child: TextButton(
                          onPressed: () => context.push('/${kind.name}/rules'),
                          child: Text(words.rules),
                        ),
                      ),
                    ],
                  ),
                  _picker(context, small ? 48 : 66),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// All four games at once; a tap brings that table forward.
  Widget _picker(BuildContext context, double high) => Row(
    children: [
      for (final (i, kind) in HomeScreen.games.indexed)
        Expanded(
          child: Semantics(
            button: true,
            selected: i == _shown,
            label: kind.title(context.words),
            onTap: () => _turn(i),
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('pick-${kind.name}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _turn(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                height: high,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: i == _shown
                      ? const Color(0x47F4C350)
                      : const Color(0x40000000),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: i == _shown ? Room.brass : const Color(0x33FFF4DC),
                    width: 2,
                  ),
                ),
                child: Image(
                  image: AssetImage(SceneFiles.pick(kind)),
                  filterQuality: FilterQuality.medium,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// The tables on their painted floor, and the pieces that float above them.
class _Tables extends StatelessWidget {
  const _Tables({
    required this.pages,
    required this.page,
    required this.time,
    required this.arrive,
    required this.enter,
    required this.sprites,
    required this.onPage,
    required this.onTap,
  });

  final PageController pages;
  final double Function() page;
  final ValueListenable<double> time;
  final Animation<double> arrive;
  final Animation<double> enter;
  final SceneSprites? sprites;
  final ValueChanged<int> onPage;
  final VoidCallback onTap;

  /// Width over height of the table pictures.
  static const _shape = 1328 / 1120;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      // As large as fits; only the outer lamps may touch the screen's edge.
      final width = min(size.width * 1.04, size.height * 0.96 * _shape);
      final height = width / _shape;
      final free = size.height - height;
      final table = Rect.fromLTWH(
        (size.width - width) / 2,
        free * 0.8,
        width,
        height,
      );
      // The floor was drawn by the same camera, in a wider picture.
      final floor = Rect.fromLTWH(
        table.left - width * 0.4036,
        table.top - height * 0.3536,
        width * 1.8072,
        height * 1.6071,
      );
      return AnimatedBuilder(
        animation: Listenable.merge([arrive, enter]),
        builder: (context, child) {
          final up = 1 - Curves.easeOutBack.transform(arrive.value);
          final near = Curves.easeIn.transform(enter.value);
          return Opacity(
            opacity: (arrive.value * 2.5).clamp(0.0, 1.0) * (1 - near * 0.4),
            child: Transform.translate(
              offset: Offset(0, up * height * 0.35 + near * height * 0.12),
              child: Transform.scale(
                scale: 1 - up * 0.25 + near * 0.28,
                child: child,
              ),
            ),
          );
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fromRect(
              rect: floor,
              child: const IgnorePointer(
                child: Image(
                  image: AssetImage(SceneFiles.floor),
                  fit: BoxFit.fill,
                  excludeFromSemantics: true,
                ),
              ),
            ),
            Positioned.fill(
              child: PageView.builder(
                controller: pages,
                clipBehavior: Clip.none,
                itemCount: HomeScreen.games.length,
                onPageChanged: onPage,
                itemBuilder: (context, i) => _table(i, table),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _Floating(
                      page: page,
                      time: time,
                      turning: pages,
                      table: table,
                      sprites: sprites,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _table(int i, Rect table) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: onTap,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fromRect(
          rect: table,
          child: AnimatedBuilder(
            animation: pages,
            builder: (context, child) {
              final away = (i - page()).clamp(-1.0, 1.0);
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0011)
                  ..rotateY(-away * 0.9)
                  ..multiply(
                    Matrix4.diagonal3Values(
                      1 - away.abs() * 0.3,
                      1 - away.abs() * 0.3,
                      1,
                    ),
                  ),
                child: child,
              );
            },
            child: Image(
              image: AssetImage(SceneFiles.table(HomeScreen.games[i])),
              fit: BoxFit.fill,
              filterQuality: FilterQuality.medium,
              gaplessPlayback: true,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Floating extends CustomPainter {
  _Floating({
    required this.page,
    required this.time,
    required Listenable turning,
    required this.table,
    required this.sprites,
  }) : super(repaint: Listenable.merge([time, turning]));

  final double Function() page;
  final ValueListenable<double> time;
  final Rect table;
  final SceneSprites? sprites;

  /// Where the lamp flames are in every table picture.
  static const _flames = [
    (0.5, 0.929),
    (0.95, 0.689),
    (0.05, 0.689),
    (0.906, 0.28),
    (0.094, 0.28),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final now = page();
    final t = time.value;
    for (var i = 0; i < HomeScreen.games.length; i++) {
      final away = i - now;
      if (away.abs() >= 1) continue;
      if (away.abs() < 0.3) _lamps(canvas, size, away, t);
      final sprites = this.sprites;
      if (sprites == null) continue;
      canvas
        ..save()
        // Nearer to the eye than the table, so it passes by faster.
        ..translate(away * size.width * 1.4, 0);
      _pieces(canvas, HomeScreen.games[i], sprites, t);
      canvas.restore();
    }
  }

  void _lamps(Canvas canvas, Size size, double away, double t) {
    for (final (i, (x, y)) in _flames.indexed) {
      final at = Offset(
        table.left + x * table.width + away * size.width,
        table.top + y * table.height,
      );
      final r = table.width * (i == 0 ? 0.12 : 0.085);
      final flicker =
          0.42 + 0.07 * sin(t * 9 + i * 1.7) + 0.05 * sin(t * 23 + i);
      paintGlow(canvas, at, r, flicker * (1 - away.abs() / 0.3));
    }
  }

  /// Small pieces drift in the two empty corners behind the board, so they
  /// never cover the game itself.
  void _pieces(Canvas canvas, GameKind kind, SceneSprites art, double t) {
    final w = table.width;
    final left = Offset(
      table.center.dx - w * 0.31,
      table.top + w * (0.012 + sin(t * 1.5) * 0.01),
    );
    final right = Offset(
      table.center.dx + w * 0.41,
      table.top + w * (0.07 + sin(t * 1.3 + 2) * 0.01),
    );
    switch (kind) {
      case GameKind.ludo:
        paintSpin(canvas, art.die, t * 0.16, left, w * 0.15);
        paintSpin(canvas, art.die, 1 - t * 0.13 % 1, right, w * 0.12);
      case GameKind.snakes:
        paintSpin(canvas, art.die, t * 0.15, left, w * 0.15);
        _piece(canvas, art.pawn, right, w * 0.13, sin(t * 0.9) * 0.2);
      case GameKind.carrom:
        _piece(canvas, art.striker, left, w * 0.13, sin(t * 0.8) * 0.3);
        _piece(canvas, art.ruby, right, w * 0.1, sin(t * 0.9 + 1) * 0.3);
      case GameKind.business:
        paintSpin(canvas, art.die, t * 0.16, left, w * 0.15);
        BusinessArt.paint(
          canvas,
          art.business,
          1,
          0,
          right,
          w * 1.5,
          turn: sin(t * 0.9) * 0.12,
        );
      case GameKind.pachisi:
        paintSpin(canvas, art.cowrie, t * 0.2, left, w * 0.12);
        paintSpin(canvas, art.cowrie, t * 0.17 + 0.4, right, w * 0.11);
      case GameKind.chess:
        _piece(canvas, art.horse, left, w * 0.17, sin(t * 1.1) * 0.14);
        _piece(canvas, art.queen, right, w * 0.16, sin(t * 0.9 + 1) * 0.16);
    }
  }

  /// A picture of a piece, [high] tall and leaning by [turn].
  void _piece(
    Canvas canvas,
    ui.Image image,
    Offset at,
    double high,
    double turn,
  ) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(turn)
      ..drawImageRect(
        image,
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
        Rect.fromCenter(
          center: Offset.zero,
          width: high * image.width / image.height,
          height: high,
        ),
        Paint()..filterQuality = FilterQuality.medium,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Floating old) =>
      old.table != table || old.sprites != sprites;
}
