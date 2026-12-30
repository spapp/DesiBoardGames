import 'dart:math';

import 'package:flutter/material.dart';

/// Marigold and rose petals falling once over the screen after a win.
class Petals extends StatefulWidget {
  const Petals({super.key});

  @override
  State<Petals> createState() => _PetalsState();
}

class _PetalsState extends State<Petals> with SingleTickerProviderStateMixin {
  late final AnimationController _fall = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );
  late final List<_Petal> _petals = _scatter();

  static List<_Petal> _scatter() {
    final random = Random(7);
    return List.generate(
      70,
      (i) => _Petal(
        x: random.nextDouble(),
        delay: random.nextDouble() * 0.4,
        size: 7 + random.nextDouble() * 8,
        sway: random.nextDouble() * 2 * pi,
        color: _colors[i % _colors.length],
      ),
    );
  }

  static const _colors = [
    Color(0xFFF7B32B),
    Color(0xFFF28C1E),
    Color(0xFFE5484D),
    Color(0xFFFFD166),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && _fall.value == 0) {
      _fall.forward();
    }
  }

  @override
  void dispose() {
    _fall.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: CustomPaint(
        painter: _PetalPainter(_petals, _fall),
        size: Size.infinite,
      ),
    ),
  );
}

class _Petal {
  const _Petal({
    required this.x,
    required this.delay,
    required this.size,
    required this.sway,
    required this.color,
  });

  final double x;
  final double delay;
  final double size;
  final double sway;
  final Color color;
}

class _PetalPainter extends CustomPainter {
  _PetalPainter(this.petals, this.fall) : super(repaint: fall);

  final List<_Petal> petals;
  final Animation<double> fall;

  @override
  void paint(Canvas canvas, Size size) {
    if (fall.value == 0 || fall.value == 1) return;
    for (final p in petals) {
      final t = (fall.value - p.delay) / 0.6;
      if (t <= 0 || t >= 1) continue;
      canvas
        ..save()
        ..translate(
          p.x * size.width + sin(t * 7 + p.sway) * 22,
          t * (size.height + 40) - 20,
        )
        ..rotate(p.sway + t * 6)
        ..scale(1, 0.45 + 0.4 * sin(t * 12 + p.sway).abs())
        ..drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 1.5,
          ),
          Paint()..color = p.color.withValues(alpha: t > 0.8 ? (1 - t) * 5 : 1),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_PetalPainter old) => false;
}
