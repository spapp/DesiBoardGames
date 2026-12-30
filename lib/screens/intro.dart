import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/l10n.dart';
import '../widgets/art.dart';
import '../widgets/scene_art.dart';

/// Whether the opening picture still covers the app.
final introProvider = NotifierProvider<Intro, bool>(Intro.new);

class Intro extends Notifier<bool> {
  @override
  bool build() => true;

  void finish() => state = false;
}

/// Words in polished brass.
class GoldText extends StatelessWidget {
  const GoldText(this.data, {super.key, this.style});

  final String data;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (box) => const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFFF3CF), Color(0xFFF7CE6B), Color(0xFFE9A83C)],
      stops: [0.15, 0.6, 1],
    ).createShader(box),
    child: Text(data, style: style?.copyWith(color: Colors.white)),
  );
}

/// The opening: it starts as the same picture on the same colour as the
/// phone's own launch screen, so the two look like one. Then the lamps come
/// up, the plate grows, the name appears, and the game room opens behind it.
/// A tap skips it.
class IntroOverlay extends ConsumerStatefulWidget {
  const IntroOverlay({super.key});

  /// Colour and picture width of the launch screens in `ios/` and `android/`.
  static const ground = Color(0xFF3B1A0E);
  static const launchWidth = 160.0;

  @override
  ConsumerState<IntroOverlay> createState() => _IntroOverlayState();
}

class _IntroOverlayState extends ConsumerState<IntroOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _show = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final AnimationController _leave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _show
        ..value = 1
        ..duration = Duration.zero;
      unawaited(Future<void>.delayed(const Duration(milliseconds: 900), _go));
    } else {
      unawaited(_show.forward().then((_) => _go()));
    }
  }

  void _go() {
    if (!mounted || _leave.isAnimating || _leave.isCompleted) return;
    unawaited(
      _leave.forward().then((_) {
        if (mounted) ref.read(introProvider.notifier).finish();
      }),
    );
  }

  @override
  void dispose() {
    _show.dispose();
    _leave.dispose();
    super.dispose();
  }

  double _part(double from, double to, Curve curve) =>
      curve.transform(((_show.value - from) / (to - from)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final words = context.words;
    final screen = MediaQuery.sizeOf(context);
    final grown = min(min(screen.width * 0.8, screen.height * 0.5), 420.0);
    final style = Theme.of(context).textTheme.headlineLarge
        ?.copyWith(fontSize: 40, height: 1.15);
    return Semantics(
      label: words.appName,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _go,
        child: AnimatedBuilder(
          animation: Listenable.merge([_show, _leave]),
          builder: (context, _) {
            final light = _part(0, 0.45, Curves.easeOut);
            final grow = _part(0.02, 0.5, Curves.easeOutBack);
            final gone = Curves.easeIn.transform(_leave.value);
            final width =
                IntroOverlay.launchWidth +
                (grown - IntroOverlay.launchWidth) * grow;
            return Opacity(
              opacity: 1 - gone,
              child: Transform.scale(
                scale: 1 + gone * 0.18,
                child: Material(
                  color: IntroOverlay.ground,
                  child: Stack(
                    fit: StackFit.expand,
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        painter: _Lights(
                          light,
                          _part(0.25, 1, Curves.easeOutCubic),
                        ),
                      ),
                      Center(
                        child: Transform.translate(
                          offset: Offset(0, -screen.height * 0.05 * grow),
                          child: OverflowBox(
                            maxWidth: double.infinity,
                            child: SizedBox(
                              width: width,
                              child: const Image(
                                image: AssetImage(SceneFiles.mark),
                                gaplessPlayback: true,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Align(
                        alignment: const Alignment(0, 0.52),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 12,
                            children: [
                              for (final (i, word)
                                  in words.appName.split(' ').indexed)
                                _word(word, i, style),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _word(String word, int i, TextStyle? style) {
    final t = _part(0.34 + i * 0.09, 0.62 + i * 0.09, Curves.easeOutBack);
    return Opacity(
      opacity: t.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, (1 - t) * 34),
        child: GoldText(word, style: style),
      ),
    );
  }
}

/// Lamp light spreading from the plate, and marigold petals thrown from it.
class _Lights extends CustomPainter {
  const _Lights(this.light, this.thrown);

  final double light;
  final double thrown;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final middle = Offset(size.width / 2, size.height * 0.46);
    final (near, far) = warmAir;
    canvas.drawRect(
      box,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.15),
          radius: 1.05,
          colors: [
            Color.lerp(IntroOverlay.ground, near, light)!,
            Color.lerp(IntroOverlay.ground, far, light)!,
          ],
        ).createShader(box),
    );
    final reach = size.width * (0.3 + 0.4 * light);
    canvas.drawCircle(
      middle,
      reach,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFB24A).withValues(alpha: 0.5 * light),
            const Color(0x00FF9A2E),
          ],
        ).createShader(Rect.fromCircle(center: middle, radius: reach)),
    );
    if (thrown <= 0 || thrown >= 1) return;
    final random = Random(7);
    for (var i = 0; i < 26; i++) {
      final angle = random.nextDouble() * 2 * pi;
      final far = (0.25 + random.nextDouble() * 0.6) * size.width * thrown;
      final fall = size.height * 0.16 * thrown * thrown;
      final long = 9 + random.nextDouble() * 9;
      canvas
        ..save()
        ..translate(
          middle.dx + cos(angle) * far,
          middle.dy + sin(angle) * far * 0.8 + fall,
        )
        ..rotate(angle + thrown * 5)
        ..scale(1, 0.45 + 0.4 * sin(thrown * 12 + i).abs());
      petals(
        canvas,
        Offset(0, long / 2),
        long,
        1,
        const [
          Color(0xFFF28A0F),
          Color(0xFFFFC03A),
          Color(0xFFD4351C),
        ][i % 3].withValues(alpha: min(1, (1 - thrown) * 2.2)),
        inner: 0,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Lights old) => old.light != light || old.thrown != thrown;
}
