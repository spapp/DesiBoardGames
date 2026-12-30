import 'dart:math';

import 'package:flutter/material.dart';

import '../app/game_kind.dart';
import 'art.dart';
import 'baked.dart';

/// Text colour in a game's own room, or null while the game still has the
/// first design (Pachisi).
Color? roomInk(GameKind kind) => switch (kind) {
  GameKind.chess ||
  GameKind.carrom ||
  GameKind.business ||
  GameKind.ludo => Room.ivory,
  GameKind.snakes => Room.ink,
  GameKind.pachisi => null,
};

/// Room above the board for the flower garland, where the screen is tall
/// enough for one.
double garlandHeight(BuildContext context, GameKind kind) =>
    kind == GameKind.ludo && MediaQuery.sizeOf(context).height >= 700 ? 34 : 0;

/// A page inside a game's own world: its ground, its ink and brass buttons.
class GameRoom extends StatelessWidget {
  const GameRoom({super.key, required this.kind, required this.builder});

  final GameKind kind;

  /// Builds a Scaffold; its context carries the room's own colours.
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final ink = roomInk(kind);
    if (ink == null) return Builder(builder: builder);
    final theme = Theme.of(context);
    final button = theme.filledButtonTheme.style ?? const ButtonStyle();
    return Stack(
      fit: StackFit.expand,
      children: [
        Baked(
          painter: _GroundPainter(
            kind,
            garlandHeight(context, kind) == 0
                ? null
                : MediaQuery.paddingOf(context).top + kToolbarHeight,
          ),
        ),
        Theme(
          data: theme.copyWith(
            scaffoldBackgroundColor: Colors.transparent,
            textTheme: theme.textTheme.apply(bodyColor: ink, displayColor: ink),
            iconTheme: theme.iconTheme.copyWith(color: ink),
            appBarTheme: theme.appBarTheme.copyWith(
              backgroundColor: Colors.transparent,
              foregroundColor: ink,
            ),
            filledButtonTheme: FilledButtonThemeData(
              style: button.copyWith(
                backgroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.disabled)
                      ? const Color(0xFFB9A67C)
                      : Room.brass,
                ),
                foregroundColor: const WidgetStatePropertyAll(Room.ink),
                side: const WidgetStatePropertyAll(
                  BorderSide(color: Room.brassEdge, width: 2),
                ),
              ),
            ),
            textButtonTheme: TextButtonThemeData(
              style: (theme.textButtonTheme.style ?? const ButtonStyle())
                  .copyWith(foregroundColor: WidgetStatePropertyAll(ink)),
            ),
          ),
          child: Builder(builder: builder),
        ),
      ],
    );
  }
}

class _GroundPainter extends CustomPainter {
  const _GroundPainter(this.kind, this.garland);

  final GameKind kind;

  /// Where the garland hangs, or null for none.
  final double? garland;

  @override
  void paint(Canvas canvas, Size size) {
    final ludo = kind == GameKind.ludo;
    final box = Offset.zero & size;
    canvas.drawRect(
      box,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.2),
          radius: 1.3,
          colors: switch (kind) {
            GameKind.chess => const [Color(0xFF31419C), Color(0xFF0A0E30)],
            GameKind.carrom => const [Color(0xFF8E261D), Color(0xFF240706)],
            GameKind.business => const [Color(0xFF1D7A4C), Color(0xFF052417)],
            GameKind.ludo => const [Color(0xFF0F4A45), Color(0xFF06302D)],
            _ => const [Color(0xFFF0D9A8), Color(0xFFD9B878)],
          },
        ).createShader(box),
    );
    if (kind == GameKind.chess ||
        kind == GameKind.carrom ||
        kind == GameKind.business) {
      // One great flower behind the board, like a painted palace floor.
      final middle = Offset(size.width / 2, size.height * 0.42);
      final r = size.longestSide * 0.62;
      final red = kind == GameKind.carrom;
      for (final (n, far, cool) in const [
        (24, 1.0, Color(0x0EA9B8FF)),
        (16, 0.74, Color(0x10A9B8FF)),
        (12, 0.48, Color(0x14FFD98A)),
      ]) {
        final color = red ? const Color(0x12FFB45A) : cool;
        petals(canvas, middle, r * far, n, color, inner: 0.25);
        canvas.drawCircle(middle, r * far, pen(color, 1.5));
      }
    } else if (ludo) {
      const flower = Color(0x297FE0CC);
      for (var row = 0; row * 48 < size.height + 24; row++) {
        for (var x = row.isOdd ? 24.0 : 0.0; x < size.width + 24; x += 48) {
          petals(canvas, Offset(x, row * 48.0), 13, 8, flower, inner: 0.3);
          canvas.drawCircle(Offset(x, row * 48.0), 2.5, fill(flower));
        }
      }
      if (garland != null) _garland(canvas, size.width, garland!);
    } else {
      final random = Random(8);
      for (var i = 0; i < 500; i++) {
        canvas.drawCircle(
          Offset(
            random.nextDouble() * size.width,
            random.nextDouble() * size.height,
          ),
          random.nextDouble() * 5,
          fill(const Color(0x0F8A4A10)),
        );
      }
    }
  }

  /// Marigolds and mango leaves, hung in loops over the door.
  void _garland(Canvas canvas, double width, double top) {
    var i = 0;
    for (var x = -10.0; x < width + 20; x += 26, i++) {
      final y = top + 6 + sin((x % 130) / 130 * pi) * 11;
      polygon(canvas, [
        Offset(x - 7, y + 6),
        Offset(x + 7, y + 6),
        Offset(x, y + 26),
      ], fill(i.isOdd ? const Color(0xFF2E7D4A) : const Color(0xFF1F6238)));
      canvas.drawLine(
        Offset(x, y + 8),
        Offset(x, y + 22),
        pen(const Color(0xFF8CC79A), 1),
      );
      for (final (r, color) in const [
        (9.5, Color(0xFFC95A00)),
        (7.6, Color(0xFFF28A0F)),
        (4.8, Color(0xFFFFC03A)),
        (1.9, Color(0xFFC95A00)),
      ]) {
        canvas.drawCircle(Offset(x + 13, y + 4), r, fill(color));
      }
    }
  }

  @override
  bool shouldRepaint(_GroundPainter old) =>
      old.kind != kind || old.garland != garland;
}

/// A seat beside the board. Its oil lamp burns while it is that player's turn.
class LampSeat extends StatelessWidget {
  const LampSeat({
    super.key,
    required this.player,
    required this.name,
    required this.lit,
    required this.ink,
    this.atEnd = false,
  });

  final int player;
  final String name;
  final bool lit;
  final Color ink;

  /// On the right-hand side of the board: lamp outside, name inside.
  final bool atEnd;

  @override
  Widget build(BuildContext context) {
    final parts = [
      Lamp(lit: lit),
      const SizedBox(width: 6),
      SizedBox.square(
        dimension: 16,
        child: CustomPaint(painter: _ShapePainter(player)),
      ),
      const SizedBox(width: 6),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            name,
            maxLines: 1,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: ink,
              height: 1.2,
              fontWeight: lit ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    ];
    return ExcludeSemantics(
      child: SizedBox(
        height: 30,
        child: Row(
          mainAxisAlignment: atEnd
              ? MainAxisAlignment.end
              : MainAxisAlignment.start,
          children: atEnd ? parts.reversed.toList() : parts,
        ),
      ),
    );
  }
}

class _ShapePainter extends CustomPainter {
  const _ShapePainter(this.player);

  final int player;

  @override
  void paint(Canvas canvas, Size size) {
    final at = size.center(Offset.zero);
    final paint = playerPaints[player];
    playerShape(canvas, player, at, size.width * 0.46, Room.ivory);
    playerShape(canvas, player, at, size.width * 0.34, paint.color);
  }

  @override
  bool shouldRepaint(_ShapePainter old) => old.player != player;
}

/// An oil lamp that burns while [lit].
class Lamp extends StatefulWidget {
  const Lamp({super.key, required this.lit});

  final bool lit;

  @override
  State<Lamp> createState() => _LampState();
}

class _LampState extends State<Lamp> with SingleTickerProviderStateMixin {
  // The flame sways when it is lit, then burns still, to save the battery.
  late final AnimationController _burn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
    value: 1,
  );

  @override
  void didUpdateWidget(Lamp old) {
    super.didUpdateWidget(old);
    if (widget.lit && !old.lit && !MediaQuery.disableAnimationsOf(context)) {
      _burn.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _burn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 28,
    child: RepaintBoundary(
      child: CustomPaint(painter: _LampPainter(widget.lit, _burn)),
    ),
  );
}

class _LampPainter extends CustomPainter {
  _LampPainter(this.lit, this.burn) : super(repaint: burn);

  final bool lit;
  final Animation<double> burn;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width * 0.46;
    canvas
      ..save()
      ..translate(size.width / 2, size.height * 0.72);
    if (lit) {
      final t = burn.value;
      final grown = min(1.0, t * 9);
      final glow = Offset(0, -s * 0.7);
      canvas.drawCircle(
        glow,
        s * 2.2,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFC454).withValues(alpha: 0.55 * grown),
              const Color(0x00FFAA3C),
            ],
          ).createShader(Rect.fromCircle(center: glow, radius: s * 2.2)),
      );
      final sway = sin(t * 34) * 0.16 * (1 - t) * s;
      void flame(double wide, double tall, Color color) => canvas.drawPath(
        Path()
          ..moveTo(-s * wide, -s * 0.3)
          ..quadraticBezierTo(-s * wide * 1.5, -s * tall * 0.6, sway, -s * tall)
          ..quadraticBezierTo(
            s * wide * 1.5,
            -s * tall * 0.6,
            s * wide,
            -s * 0.3,
          )
          ..close(),
        fill(color),
      );
      flame(0.22, 0.4 + grown, const Color(0xFFFF9A2E));
      flame(0.1, 0.38 + 0.6 * grown, const Color(0xFFFFF2B8));
    }
    final bowl = Path()
      ..moveTo(-s * 0.85, -s * 0.3)
      ..quadraticBezierTo(-s * 0.6, s * 0.5, 0, s * 0.5)
      ..quadraticBezierTo(s * 0.6, s * 0.5, s * 0.95, -s * 0.42)
      ..quadraticBezierTo(0, -s * 0.12, -s * 0.85, -s * 0.3)
      ..close();
    canvas
      ..drawPath(
        bowl,
        fill(lit ? const Color(0xFFC2602A) : const Color(0xFF7A4A30)),
      )
      ..drawPath(bowl, pen(const Color(0xFF5A240C), s * 0.09))
      ..restore();
  }

  @override
  bool shouldRepaint(_LampPainter old) => old.lit != lit;
}

/// The brass plate the dice are thrown on. Tap it to throw.
class Thali extends StatelessWidget {
  const Thali({
    super.key,
    required this.size,
    required this.label,
    required this.onTap,
    required this.child,
  });

  final double size;
  final String label;

  /// Null when a throw is not due.
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ready = onTap != null;
    return Semantics(
      button: true,
      enabled: ready,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: ready ? Room.ivory : Colors.transparent,
                      width: 4,
                    ),
                    boxShadow: [
                      if (ready)
                        const BoxShadow(
                          color: Color(0x99FFC454),
                          blurRadius: 18,
                          spreadRadius: 1,
                        ),
                    ],
                  ),
                ),
              ),
              const Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.all(3),
                  child: Baked(painter: _PlatePainter()),
                ),
              ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _PlatePainter extends CustomPainter {
  const _PlatePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final middle = box.center;
    final r = size.width / 2;
    canvas
      ..drawCircle(middle, r, Paint()..shader = brassShader(box))
      ..drawCircle(middle, r * 0.93, fill(const Color(0xFF8A5A1C)))
      ..drawCircle(
        middle,
        r * 0.9,
        Paint()..shader = brassShader(box, upsideDown: true),
      );
    petals(canvas, middle, r * 0.82, 16, const Color(0x597A4A12), inner: 0.55);
  }

  @override
  bool shouldRepaint(_PlatePainter old) => false;
}
