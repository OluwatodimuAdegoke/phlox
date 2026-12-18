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
    required this.paper,
    required this.paperEdge,
    required this.dotLater,
    required this.danger,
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

  /// The white border of a photo "print" in the viewer, and its outline.
  final Color paper;
  final Color paperEdge;

  /// Dots for photos later in the day on the viewer's day thread.
  final Color dotLater;

  /// Failures and destructive actions ("2 failed", "sign out").
  final Color danger;

  /// Text printed on the paper (frame number, time). Same in both modes,
  /// since the paper is light in both.
  static const paperText = Color(0xFF55575E);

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
    paper: Color(0xFFFFFFFF),
    paperEdge: Color(0xFFE4E2DB),
    dotLater: Color(0xFFA9A69E),
    danger: Color(0xFFB42318),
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
    paper: Color(0xFFE9E7E1),
    paperEdge: Color(0xFFE9E7E1),
    dotLater: Color(0xFF55575E),
    danger: Color(0xFFF97066),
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
    Color? paper,
    Color? paperEdge,
    Color? dotLater,
    Color? danger,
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
      paper: paper ?? this.paper,
      paperEdge: paperEdge ?? this.paperEdge,
      dotLater: dotLater ?? this.dotLater,
      danger: danger ?? this.danger,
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
      paper: l(paper, other.paper),
      paperEdge: l(paperEdge, other.paperEdge),
      dotLater: l(dotLater, other.dotLater),
      danger: l(danger, other.danger),
    );
  }
}
