import 'package:flutter/material.dart';
import 'package:flutter_scene/scene.dart' show SceneView;

import '../games/race/race_session.dart';
import '../l10n/l10n.dart';
import '../screens/race_setup_screen.dart' show colorNames;
import 'ludo_stage.dart';
import 'trial_log.dart';

/// The Ludo board in 3D. Tap a glowing token to move it, tap the plate to
/// throw, drag sideways to look round the pieces.
class Ludo3D extends StatefulWidget {
  const Ludo3D({
    super.key,
    required this.session,
    required this.active,
    required this.onRoll,
    required this.onToken,
    required this.onFailed,
    this.onReady,
  });

  final RaceSession session;

  /// The player to move, or null once the game is over.
  final int? active;
  final VoidCallback onRoll;
  final ValueChanged<int> onToken;

  /// This phone cannot show 3D: the flat board should take over.
  final VoidCallback onFailed;
  final ValueChanged<LudoStage>? onReady;

  @override
  State<Ludo3D> createState() => _Ludo3DState();
}

class _Ludo3DState extends State<Ludo3D> {
  // Made in [_load], never sooner: see there.
  late final LudoStage _stage;
  bool _made = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // On Android phones that draw with OpenGL, starting 3D before the app has
    // drawn its first screen freezes the app for good (flutter/flutter#193890,
    // which flutter_scene 0.24.3 does not guard against). So draw one first.
    await WidgetsBinding.instance.waitUntilFirstFrameRasterized;
    if (!mounted) return;
    trialLog('TRIAL3D starting');
    final watch = Stopwatch()..start();
    try {
      _stage = LudoStage();
      _made = true;
      await _stage.build();
    } on Object catch (error, stack) {
      trialLog('TRIAL3D failed: $error\n$stack');
      if (mounted) widget.onFailed();
      return;
    }
    trialLog('TRIAL3D built in ${watch.elapsedMilliseconds} ms');
    if (!mounted) return;
    _stage.follow(widget.session, active: widget.active);
    setState(() => _ready = true);
    widget.onReady?.call(_stage);
  }

  @override
  void didUpdateWidget(Ludo3D old) {
    super.didUpdateWidget(old);
    if (_ready) _stage.follow(widget.session, active: widget.active);
  }

  @override
  void dispose() {
    if (_made) _stage.dispose();
    super.dispose();
  }

  bool get _canRoll =>
      widget.session.phase == RacePhase.roll && widget.session.personsTurn;

  void _tap(Offset at, Size size) {
    final player = widget.session.game.turn;
    int? best;
    var reach = 44.0;
    for (final token in widget.session.movable) {
      final spot = _stage.tokenOnScreen(player, token, size);
      if (spot == null) continue;
      final away = (spot - at).distance;
      if (away < reach) {
        reach = away;
        best = token;
      }
    }
    if (best != null) return widget.onToken(best);
    if (!_canRoll) return;
    final plate = _stage.plateOnScreen(size);
    if (plate == null) return;
    final (middle, radius) = plate;
    if ((at - middle).distance < radius * 1.15) widget.onRoll();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Center(child: CircularProgressIndicator());
    }
    _stage.still = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        _stage.frame(size);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: (tap) => _tap(tap.localPosition, size),
          onHorizontalDragUpdate: (drag) =>
              _stage.turnBy(-drag.delta.dx / size.width * 1.4),
          child: Stack(
            fit: StackFit.expand,
            children: [
              SceneView(
                _stage.scene,
                cameraBuilder: (_) => _stage.camera,
                onTick: (_, seconds) => _stage.tick(seconds),
                warmUp: true,
                loadingBuilder: (_, _) =>
                    const Center(child: CircularProgressIndicator()),
              ),
              ..._spoken(context, size),
            ],
          ),
        );
      },
    );
  }

  /// Buttons for screen readers, laid over the plate and the free tokens.
  List<Widget> _spoken(BuildContext context, Size size) {
    final words = context.words;
    final player = widget.session.game.turn;
    Widget button(Offset at, String label, VoidCallback onTap) => Positioned(
      left: at.dx - 28,
      top: at.dy - 28,
      width: 56,
      height: 56,
      child: Semantics(
        button: true,
        label: label,
        onTap: onTap,
        child: const SizedBox.expand(),
      ),
    );
    final plate = _canRoll ? _stage.plateOnScreen(size) : null;
    return [
      if (plate != null) button(plate.$1, words.rollNow, widget.onRoll),
      for (final token in widget.session.movable)
        if (_stage.tokenOnScreen(player, token, size) case final Offset at)
          button(
            at,
            '${colorNames(words)[player]} ${token + 1}',
            () => widget.onToken(token),
          ),
    ];
  }
}
