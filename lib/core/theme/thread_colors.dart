import 'package:flutter/material.dart';

/// Thread's palette, taken from the design canvas ("Tangerine" theme).
///
/// Read it in widgets with `ThreadColors.of(context)`.
@immutable
class ThreadColors extends ThemeExtension<ThreadColors> {
  const ThreadColors({
    required this.background,
    required this.ink,
    required this.muted,
    required this.line,
    required this.thread,
    required this.tick,
    required this.accent,
    required this.onAccent,
    required this.switchOff,
  });

  /// Page background: warm paper in light mode, near-black in dark mode.
  final Color background;

  /// Main text and the knots on the thread.
  final Color ink;

  /// Secondary text, inactive tabs, icons.
  final Color muted;

  /// Borders and the empty part of progress lines.
  final Color line;

  /// The vertical thread down the left edge of the grid.
  final Color thread;

  /// Small tick marks on the month ruler.
  final Color tick;

  /// Tangerine. Used only for what's active.
  final Color accent;

  /// Text drawn on top of an accent fill.
  final Color onAccent;

  /// Track of a switch that is off.
  final Color switchOff;

  static const light = ThreadColors(
    background: Color(0xFFF7F4EF),
    ink: Color(0xFF17181B),
    muted: Color(0xFF6B6E76),
    line: Color(0xFFDDDAD2),
    thread: Color(0xFFC9C7C0),
    tick: Color(0xFFB5B2AA),
    accent: Color(0xFFFF5A1F),
    onAccent: Color(0xFF1A0A00),
    switchOff: Color(0xFFC9C7C0),
  );

  static const dark = ThreadColors(
    background: Color(0xFF121212),
    ink: Color(0xFFE3E3E0),
    muted: Color(0xFF8B8D94),
    line: Color(0xFF2F3136),
    thread: Color(0xFF3A3C42),
    tick: Color(0xFF4A4C52),
    accent: Color(0xFFFF7A45),
    onAccent: Color(0xFF121212),
    switchOff: Color(0xFF3A3C42),
  );

  static ThreadColors of(BuildContext context) =>
      Theme.of(context).extension<ThreadColors>()!;

  @override
  ThreadColors copyWith({
    Color? background,
    Color? ink,
    Color? muted,
    Color? line,
    Color? thread,
    Color? tick,
    Color? accent,
    Color? onAccent,
    Color? switchOff,
  }) {
    return ThreadColors(
      background: background ?? this.background,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      line: line ?? this.line,
      thread: thread ?? this.thread,
      tick: tick ?? this.tick,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      switchOff: switchOff ?? this.switchOff,
    );
  }

  @override
  ThreadColors lerp(ThreadColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return ThreadColors(
      background: l(background, other.background),
      ink: l(ink, other.ink),
      muted: l(muted, other.muted),
      line: l(line, other.line),
      thread: l(thread, other.thread),
      tick: l(tick, other.tick),
      accent: l(accent, other.accent),
      onAccent: l(onAccent, other.onAccent),
      switchOff: l(switchOff, other.switchOff),
    );
  }
}
