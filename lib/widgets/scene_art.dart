import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/game_kind.dart';

/// Pictures rendered once from the 3D game room. They cost a phone no more
/// than any other picture, so the home page is smooth on cheap phones too.
abstract final class SceneFiles {
  static const mark = 'assets/scene/mark.webp';
  static const floor = 'assets/scene/floor.webp';
  static const chessBoard = 'assets/scene/chess_board.webp';
  static const businessBoard = 'assets/scene/business_board.webp';
  static const carromBoard = 'assets/scene/carrom_board.webp';

  static String table(GameKind kind) => 'assets/scene/table_${kind.name}.webp';

  static String pick(GameKind kind) => 'assets/scene/pick_${kind.name}.webp';

  static final all = [
    mark,
    floor,
    chessBoard,
    businessBoard,
    carromBoard,
    for (final k in GameKind.values) ...[table(k), pick(k)],
  ];
}

/// The pieces that move above the tables.
class SceneSprites {
  const SceneSprites({
    required this.die,
    required this.cowrie,
    required this.pawn,
    required this.horse,
    required this.queen,
    required this.chess,
    required this.business,
    required this.carrom,
    required this.striker,
    required this.ruby,
  });

  /// One full tumble each, as six columns by four rows of pictures.
  final ui.Image die;
  final ui.Image cowrie;
  final ui.Image pawn;
  final ui.Image horse;
  final ui.Image queen;

  /// Every chess piece: white, black, and their shadows, a row each, from
  /// pawn to king.
  final ui.Image chess;

  /// Tokens, houses, coins, dice and shadows of Business.
  final ui.Image business;

  /// White coin, black coin, queen, striker and two shadows, from above.
  final ui.Image carrom;

  /// The striker and the queen by themselves, seen from the side.
  final ui.Image striker;
  final ui.Image ruby;
}

final sceneSpritesProvider = FutureProvider<SceneSprites>((ref) async {
  Future<ui.Image> load(String name) async {
    final data = await rootBundle.load('assets/scene/$name.webp');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    ref.onDispose(image.dispose);
    return image;
  }

  return SceneSprites(
    die: await load('die_spin'),
    cowrie: await load('cow_spin'),
    pawn: await load('peg'),
    horse: await load('horse'),
    queen: await load('queen'),
    chess: await load('chess_set'),
    business: await load('business_set'),
    carrom: await load('carrom_set'),
    striker: await load('striker'),
    ruby: await load('ruby'),
  );
});

/// Loads a picture before it is shown, so it does not pop in.
Future<void> loadPicture(String asset) {
  final done = Completer<void>();
  final stream = AssetImage(asset).resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  void finish() {
    stream.removeListener(listener);
    if (!done.isCompleted) done.complete();
  }

  listener = ImageStreamListener(
    (_, _) => finish(),
    onError: (_, _) => finish(),
  );
  stream.addListener(listener);
  return done.future;
}

/// Paints one frame of a tumbling piece. [turns] of 1 is a whole tumble.
void paintSpin(
  Canvas canvas,
  ui.Image sheet,
  double turns,
  Offset middle,
  double size,
) {
  final frame = (turns * 24).floor() % 24;
  final cell = sheet.width / 6;
  canvas.drawImageRect(
    sheet,
    Rect.fromLTWH(frame % 6 * cell, frame ~/ 6 * cell, cell, cell),
    Rect.fromCenter(center: middle, width: size, height: size),
    Paint()..filterQuality = FilterQuality.medium,
  );
}

/// A soft round light, drawn once and then only stamped, which costs a cheap
/// phone far less than a new gradient for every lamp and spark in every frame.
final ui.Image _glow = () {
  const middle = Offset(32, 32);
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawCircle(
    middle,
    32,
    Paint()
      ..shader = ui.Gradient.radial(middle, 32, const [
        Color(0xFFFFB85A),
        Color(0x00FF9A2E),
      ]),
  );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(64, 64);
  picture.dispose();
  return image;
}();

void paintGlow(Canvas canvas, Offset at, double radius, double strength) {
  canvas.drawImageRect(
    _glow,
    const Rect.fromLTWH(0, 0, 64, 64),
    Rect.fromCircle(center: at, radius: radius),
    Paint()
      ..blendMode = BlendMode.plus
      ..filterQuality = FilterQuality.low
      ..color = Color.fromRGBO(255, 255, 255, strength.clamp(0.0, 1.0)),
  );
}

/// The warm brown of the opening and the language page.
const warmAir = (Color(0xFF7A4522), Color(0xFF170A05));

/// The colours of the air in each game's room: near the light, and far.
(Color, Color) roomAir(GameKind kind) => switch (kind) {
  GameKind.chess => const (Color(0xFF2E3F9E), Color(0xFF070A26)),
  GameKind.business => const (Color(0xFF2C7F3F), Color(0xFF04170C)),
  GameKind.carrom => const (Color(0xFF9A2A20), Color(0xFF1C0504)),
  GameKind.ludo => const (Color(0xFF0F6E66), Color(0xFF031A1C)),
  GameKind.snakes => const (Color(0xFF9C4715), Color(0xFF1E0A04)),
  GameKind.pachisi => const (Color(0xFF74204F), Color(0xFF17040F)),
};

/// Seconds since the page opened, for everything that floats or flickers.
/// It stands still while the page is covered, or when the phone asks for less
/// motion.
class SceneClock extends StatefulWidget {
  const SceneClock({super.key, required this.builder});

  final Widget Function(BuildContext context, ValueListenable<double> time)
  builder;

  @override
  State<SceneClock> createState() => _SceneClockState();
}

class _SceneClockState extends State<SceneClock>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _time = ValueNotifier(1);
  late final Ticker _ticker = createTicker(
    (elapsed) => _time.value = 1 + elapsed.inMicroseconds / 1e6,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _ticker.isActive) _ticker.stop();
    if (!still && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _time);
}

/// The colour of the room. [air] may change as pages turn.
class RoomAir extends CustomPainter {
  RoomAir({required this.air, Listenable? turning}) : super(repaint: turning);

  final (Color, Color) Function() air;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final (near, far) = air();
    canvas.drawRect(
      box,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.25),
          radius: 1.05,
          colors: [near, far],
        ).createShader(box),
    );
  }

  @override
  bool shouldRepaint(RoomAir old) => true;
}

/// Slow sparks rising from the lamps.
class Sparks extends CustomPainter {
  Sparks({required this.time}) : super(repaint: time);

  final ValueListenable<double> time;

  static final _sparks = () {
    final random = Random(4);
    return [
      for (var i = 0; i < 16; i++)
        (
          x: random.nextDouble(),
          y: random.nextDouble(),
          size: 3 + random.nextDouble() * 11,
          speed: 0.008 + random.nextDouble() * 0.02,
          phase: random.nextDouble() * 6,
        ),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    for (final s in _sparks) {
      final y = (s.y - t * s.speed) % 1.0;
      final at = Offset(
        (s.x + sin(t * 0.3 + s.phase) * 0.02) * size.width,
        y * size.height,
      );
      final glow =
          (0.22 + 0.14 * sin(t * 1.3 + s.phase)) *
          min(1, (1 - y) * 4) *
          min(1, y * 6);
      paintGlow(canvas, at, s.size, glow);
    }
  }

  @override
  bool shouldRepaint(Sparks old) => old.time != time;
}
