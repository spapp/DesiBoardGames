import 'package:flutter/material.dart';

import 'art.dart';

/// A thick brass button that sinks when it is pressed.
class BrassButton extends StatefulWidget {
  const BrassButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  State<BrassButton> createState() => _BrassButtonState();
}

class _BrassButtonState extends State<BrassButton> {
  static const _depth = 7.0;
  static final _shape = BorderRadius.circular(22);
  bool _down = false;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF8A4E12),
      borderRadius: _shape,
      boxShadow: const [
        BoxShadow(
          color: Color(0x80000000),
          offset: Offset(0, 8),
          blurRadius: 18,
        ),
      ],
    ),
    child: AnimatedPadding(
      duration: const Duration(milliseconds: 70),
      padding: EdgeInsets.only(
        top: _down ? _depth - 2 : 0,
        bottom: _down ? 2 : _depth,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: _shape,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, 0.45, 1],
              colors: [Color(0xFFFFEDAF), Color(0xFFF4C350), Color(0xFFDD9630)],
            ),
            border: Border.all(color: const Color(0x99FFF6D8), width: 1.5),
          ),
          child: InkWell(
            borderRadius: _shape,
            onTap: widget.onPressed,
            onHighlightChanged: (down) => setState(() => _down = down),
            child: Container(
              constraints: const BoxConstraints(minHeight: 58),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              alignment: Alignment.center,
              // Long words shrink to one line instead of breaking in the middle.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  widget.label,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(color: Room.ink, fontSize: 23, height: 1.15),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A round button in dark glass with a brass rim.
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    icon: Icon(icon, size: 26),
    style: IconButton.styleFrom(
      fixedSize: const Size.square(50),
      foregroundColor: Room.ivory,
      backgroundColor: const Color(0x8C140805),
      side: const BorderSide(color: Color(0x80F2C75C), width: 1.5),
    ),
  );
}
