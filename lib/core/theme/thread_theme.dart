import 'package:flutter/material.dart';

import 'thread_colors.dart';

/// Text styles. Geist for words, Geist Mono for numbers and dates.
///
/// The fonts are variable fonts, so the weight is also passed as a `wght`
/// variation; `fontWeight` alone doesn't move a variable font's axis.
abstract final class ThreadText {
  static TextStyle sans(double size, {FontWeight weight = FontWeight.w400, Color? color, double? letterSpacing}) {
    return TextStyle(
      fontFamily: 'Geist',
      fontSize: size,
      fontWeight: weight,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
      color: color,
      letterSpacing: letterSpacing,
      height: 1.25,
    );
  }

  static TextStyle mono(double size, {FontWeight weight = FontWeight.w400, Color? color}) {
    return TextStyle(
      fontFamily: 'GeistMono',
      fontSize: size,
      fontWeight: weight,
      fontVariations: [FontVariation('wght', weight.value.toDouble())],
      fontFeatures: const [FontFeature.tabularFigures()],
      color: color,
      height: 1.25,
    );
  }
}

abstract final class ThreadTheme {
  static ThemeData light() => _light;
  static ThemeData dark() => _dark;

  static final _light = _build(Brightness.light, ThreadColors.light);
  static final _dark = _build(Brightness.dark, ThreadColors.dark);

  static ThemeData _build(Brightness brightness, ThreadColors c) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: c.onAccent,
      secondary: c.accent,
      onSecondary: c.onAccent,
      error: const Color(0xFFD64545),
      onError: Colors.white,
      surface: c.background,
      onSurface: c.ink,
    );
    return ThemeData(
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.background,
      fontFamily: 'Geist',
      // Minimal look: no ripples.
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      textTheme: TextTheme(bodyMedium: ThreadText.sans(15, color: c.ink)),
      extensions: [c],
    );
  }
}
