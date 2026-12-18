import 'package:flutter/material.dart';

import '../theme/thread_colors.dart';
import '../theme/thread_theme.dart';

/// Bottom navigation: lowercase mono text tabs, a dot marks the active one.
class ThreadTabBar extends StatelessWidget {
  const ThreadTabBar({super.key, required this.labels, required this.selected, required this.onSelect});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = ThreadColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.background,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (var i = 0; i < labels.length; i++)
                _Tab(label: labels[i], active: i == selected, onTap: () => onSelect(i)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = ThreadColors.of(context);
    return Semantics(
      selected: active,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 72),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: active ? 7 : 0,
                height: 7,
                margin: EdgeInsets.only(right: active ? 8 : 0),
                decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
              ),
              Text(label, style: ThreadText.mono(13, color: active ? c.ink : c.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two or more text options side by side, the active one underlined.
/// Used for the graph / grid switch at the top of the Photos tab.
class TextSegments extends StatelessWidget {
  const TextSegments({super.key, required this.labels, required this.selected, required this.onSelect, this.dark = false});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  /// Force dark colors (the graph is always dark).
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final c = dark ? ThreadColors.dark : ThreadColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < labels.length; i++)
          Padding(
            padding: EdgeInsets.only(right: i == labels.length - 1 ? 0 : 18),
            child: Semantics(
              selected: i == selected,
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(i),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  alignment: Alignment.center,
                  child: Container(
                    padding: const EdgeInsets.only(bottom: 3),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: i == selected ? c.ink : Colors.transparent, width: 1.5),
                      ),
                    ),
                    child: Text(labels[i], style: ThreadText.sans(15, color: i == selected ? c.ink : c.muted)),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The thin backup progress line under the page title.
class BackupLine extends StatelessWidget {
  const BackupLine({super.key, required this.progress, required this.label, required this.trailing, this.onTap, this.dark = false});

  final double progress;
  final String label;
  final String trailing;
  final VoidCallback? onTap;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final c = dark ? ThreadColors.dark : ThreadColors.of(context);
    return Semantics(
      button: onTap != null,
      label: '$label, $trailing',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 2,
                child: Stack(
                  children: [
                    Positioned.fill(child: ColoredBox(color: c.line)),
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: progress.clamp(0.0, 1.0),
                        child: ColoredBox(color: c.accent),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(label, style: ThreadText.mono(11, color: c.muted)),
                  Text(trailing, style: ThreadText.mono(11, color: c.muted)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// On/off switch: 36x20 track, accent when on, inside a 44x44 tap area.
class ThreadSwitch extends StatelessWidget {
  const ThreadSwitch({super.key, required this.value, required this.onChanged, this.label});

  final bool value;
  final ValueChanged<bool> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = ThreadColors.of(context);
    return Semantics(
      toggled: value,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Align(
            alignment: Alignment.centerRight,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 36,
              height: 20,
              decoration: BoxDecoration(
                color: value ? c.accent : c.switchOff,
                borderRadius: BorderRadius.circular(10),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 16,
                  height: 16,
                  margin: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A knot on the thread: a filled circle.
class Knot extends StatelessWidget {
  const Knot({super.key, required this.size, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color ?? ThreadColors.of(context).ink, shape: BoxShape.circle),
    );
  }
}

/// The settings icon from the designs: two sliders.
class SettingsIcon extends StatelessWidget {
  const SettingsIcon({super.key, this.color, this.size = 22});

  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SlidersPainter(color ?? ThreadColors.of(context).muted),
    );
  }
}

class _SlidersPainter extends CustomPainter {
  _SlidersPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * s;
    void line(double x1, double y1, double x2, double y2) => canvas.drawLine(Offset(x1 * s, y1 * s), Offset(x2 * s, y2 * s), p);
    line(4, 7, 14, 7);
    line(18, 7, 20, 7);
    line(4, 17, 8, 17);
    line(12, 17, 20, 17);
    canvas.drawCircle(Offset(16 * s, 7 * s), 2 * s, p);
    canvas.drawCircle(Offset(10 * s, 17 * s), 2 * s, p);
  }

  @override
  bool shouldRepaint(_SlidersPainter old) => old.color != color;
}

/// Big lowercase page title ("photos", "search", "library").
class PageTitle extends StatelessWidget {
  const PageTitle(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(
        text,
        style: ThreadText.sans(32, weight: FontWeight.w500, color: color ?? ThreadColors.of(context).ink, letterSpacing: -0.64),
      ),
    );
  }
}

enum ThreadIconKind { back, more, heart, heartFilled, close, caretDown }

/// Thin line icons from the designs (24-unit grid, 1.6 stroke), drawn
/// directly so they match the type instead of a stock icon font.
class ThreadIcon extends StatelessWidget {
  const ThreadIcon(this.kind, {super.key, this.color, this.size = 22});

  final ThreadIconKind kind;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.square(size), painter: _IconPainter(kind, color ?? ThreadColors.of(context).ink));
  }
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.kind, this.color);

  final ThreadIconKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.scale(s);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (kind) {
      case ThreadIconKind.back:
        canvas.drawPath(Path()..moveTo(15, 5)..lineTo(8, 12)..lineTo(15, 19), stroke);
      case ThreadIconKind.caretDown:
        canvas.drawPath(Path()..moveTo(7, 9.5)..lineTo(17, 9.5)..lineTo(12, 15.5)..close(), Paint()..color = color);
      case ThreadIconKind.close:
        canvas.drawLine(const Offset(6, 6), const Offset(18, 18), stroke);
        canvas.drawLine(const Offset(18, 6), const Offset(6, 18), stroke);
      case ThreadIconKind.more:
        final fill = Paint()..color = color;
        for (final x in [5.0, 12.0, 19.0]) {
          canvas.drawCircle(Offset(x, 12), 1.6, fill);
        }
      case ThreadIconKind.heart:
      case ThreadIconKind.heartFilled:
        // M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z
        final heart = Path()
          ..moveTo(12, 20)
          ..cubicTo(12, 20, 5, 15.6, 5, 10)
          ..arcToPoint(const Offset(12, 7.4), radius: const Radius.circular(4))
          ..arcToPoint(const Offset(19, 10), radius: const Radius.circular(4))
          ..cubicTo(19, 15.6, 12, 20, 12, 20)
          ..close();
        if (kind == ThreadIconKind.heartFilled) canvas.drawPath(heart, Paint()..color = color);
        canvas.drawPath(heart, stroke);
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.kind != kind || old.color != color;
}

/// "x works once Thread is connected to immich": for buttons whose real
/// action arrives in phase 2.
void showComingLater(BuildContext context, String what) {
  final c = ThreadColors.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.ink,
      duration: const Duration(seconds: 2),
      content: Text('$what works once Thread is connected to immich', style: ThreadText.mono(12, color: c.background)),
    ));
}
