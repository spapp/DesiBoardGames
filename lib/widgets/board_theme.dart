import 'package:flutter/material.dart';

import 'art.dart';

/// The app's own colours: wet slate, chalk, turmeric and kumkum.
abstract final class Hue {
  static const slate = Color(0xFF17323A);
  static const slateUp = Color(0xFF214650);
  static const slateEdge = Color(0xFF35606B);
  static const chalk = Color(0xFFF5EFE2);
  static const chalkDim = Color(0xFFB4C4C4);
  static const turmeric = Color(0xFFF7B32B);
  static const kumkum = Color(0xFFE5484D);
  static const leaf = Color(0xFF35B27A);
  static const sky = Color(0xFF4C9BE8);
  static const night = Color(0xFF0D1F25);
}

/// Boards the player can choose. Stone is free; the rest are unlocked.
enum BoardLook {
  stone(
    ground: Color(0xFF274C56),
    edge: Color(0xFF3C6A75),
    line: Color(0xFFF5EFE2),
    glow: Color(0xFFF7B32B),
    paper: Color(0xFFF5EFE2),
  ),
  earth(
    ground: Color(0xFF9A3F26),
    edge: Color(0xFFB9583B),
    line: Color(0xFFFFF4DF),
    glow: Color(0xFFFFD166),
    paper: Color(0xFFFFF1DA),
  ),
  leaf(
    ground: Color(0xFF2B6A3F),
    edge: Color(0xFF48905C),
    line: Color(0xFFF1F7DC),
    glow: Color(0xFFFFC93C),
    paper: Color(0xFFF3F7E1),
  ),
  indigo(
    ground: Color(0xFF29307A),
    edge: Color(0xFF4A54AE),
    line: Color(0xFFEDEBFF),
    glow: Color(0xFFFFB84D),
    paper: Color(0xFFF1EFFF),
  );

  const BoardLook({
    required this.ground,
    required this.edge,
    required this.line,
    required this.glow,
    required this.paper,
  });

  final Color ground;
  final Color edge;
  final Color line;
  final Color glow;
  final Color paper;
}

/// Red, green, yellow and blue, clockwise from the top left.
final ludoColors = [for (final p in playerPaints) p.color];

ThemeData buildTheme(String language) {
  final family = switch (language) {
    'ta' => 'BalooThambi2',
    'te' => 'BalooTammudu2',
    'kn' => 'BalooTamma2',
    _ => 'Baloo2',
  };
  const scheme = ColorScheme.dark(
    primary: Hue.turmeric,
    onPrimary: Hue.night,
    secondary: Hue.leaf,
    onSecondary: Hue.night,
    error: Hue.kumkum,
    surface: Hue.slate,
    onSurface: Hue.chalk,
    onSurfaceVariant: Hue.chalkDim,
    outline: Hue.slateEdge,
  );
  final base = ThemeData(
    colorScheme: scheme,
    fontFamily: family,
    fontFamilyFallback: const [
      'Baloo2',
      'BalooThambi2',
      'BalooTammudu2',
      'BalooTamma2',
    ],
    scaffoldBackgroundColor: Hue.slate,
  );
  TextStyle style(double size, FontWeight weight, double height) => TextStyle(
    fontSize: size,
    fontWeight: weight,
    height: height,
    color: Hue.chalk,
  );
  return base.copyWith(
    textTheme: base.textTheme.merge(
      TextTheme(
        headlineLarge: style(34, FontWeight.w700, 1.15),
        headlineMedium: style(27, FontWeight.w700, 1.2),
        titleLarge: style(21, FontWeight.w700, 1.25),
        titleMedium: style(18, FontWeight.w700, 1.3),
        bodyLarge: style(17, FontWeight.w500, 1.4),
        bodyMedium: style(15.5, FontWeight.w500, 1.4),
        labelLarge: style(17, FontWeight.w700, 1.2),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Hue.slate,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 54),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: TextStyle(
          fontFamily: family,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Hue.chalk,
        minimumSize: const Size(48, 48),
        textStyle: TextStyle(
          fontFamily: family,
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Hue.chalk,
      contentTextStyle: TextStyle(
        fontFamily: family,
        color: Hue.night,
        fontSize: 15.5,
        fontWeight: FontWeight.w500,
      ),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: Hue.slateUp),
  );
}

/// Lifts a board off the page, like a slab on a table.
BoxDecoration boardShadow(double width) => BoxDecoration(
  borderRadius: BorderRadius.circular(width * 0.055),
  boxShadow: [
    BoxShadow(
      color: const Color(0x66000000),
      offset: Offset(0, width * 0.018),
      blurRadius: width * 0.035,
    ),
  ],
);
