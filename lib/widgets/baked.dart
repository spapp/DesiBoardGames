import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Paints a detailed picture once and then shows the finished image, so a
/// moving token never makes a cheap phone draw the whole board again.
class Baked extends StatefulWidget {
  const Baked({super.key, required this.painter});

  final CustomPainter painter;

  @override
  State<Baked> createState() => _BakedState();
}

class _BakedState extends State<Baked> {
  late final AppLifecycleListener _life;
  ui.Image? _image;
  Size _size = Size.zero;
  double _ratio = 0;

  @override
  void initState() {
    super.initState();
    // Android can drop graphics memory while the app is in the background.
    _life = AppLifecycleListener(
      onRestart: () {
        if (mounted) setState(() => _size = Size.zero);
      },
    );
  }

  @override
  void didUpdateWidget(Baked old) {
    super.didUpdateWidget(old);
    if (widget.painter.runtimeType != old.painter.runtimeType ||
        widget.painter.shouldRepaint(old.painter)) {
      _size = Size.zero;
    }
  }

  @override
  void dispose() {
    _life.dispose();
    _image?.dispose();
    super.dispose();
  }

  void _bake(Size size, double ratio) {
    if (size.isEmpty || (size == _size && ratio == _ratio)) return;
    _size = size;
    _ratio = ratio;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(ratio);
    widget.painter.paint(canvas, size);
    final picture = recorder.endRecording();
    final before = _image;
    _image = picture.toImageSync(
      (size.width * ratio).ceil(),
      (size.height * ratio).ceil(),
    );
    picture.dispose();
    // The last frame may still be using the old one.
    if (before != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => before.dispose());
    }
  }

  @override
  Widget build(BuildContext context) {
    final ratio = min(MediaQuery.devicePixelRatioOf(context), 3.0);
    return LayoutBuilder(
      builder: (context, box) {
        _bake(box.biggest, ratio);
        final image = _image;
        return RepaintBoundary(
          child: image == null
              ? const SizedBox.expand()
              : CustomPaint(
                  size: box.biggest,
                  painter: _ImagePainter(image, ratio),
                ),
        );
      },
    );
  }
}

class _ImagePainter extends CustomPainter {
  const _ImagePainter(this.image, this.ratio);

  final ui.Image image;
  final double ratio;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
    image,
    Offset.zero & (size * ratio),
    Offset.zero & size,
    Paint()..filterQuality = FilterQuality.medium,
  );

  @override
  bool shouldRepaint(_ImagePainter old) =>
      !identical(old.image, image) || old.ratio != ratio;
}
