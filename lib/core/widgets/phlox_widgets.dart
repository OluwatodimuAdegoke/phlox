import 'dart:math';
import 'package:flutter/material.dart';

import '../theme/phlox_colors.dart';
import '../theme/phlox_theme.dart';
import 'pressable.dart';

/// Bottom navigation: lowercase mono text tabs, a dot marks the active one.
class PhloxTabBar extends StatelessWidget {
  const PhloxTabBar({super.key, required this.labels, required this.selected, required this.onSelect});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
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
    final c = PhloxColors.of(context);
    return Semantics(
      selected: active,
      button: true,
      child: Pressable(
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
              Text(label, style: PhloxText.mono(13, color: active ? c.ink : c.muted)),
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
    final c = dark ? PhloxColors.dark : PhloxColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < labels.length; i++)
          Padding(
            padding: EdgeInsets.only(right: i == labels.length - 1 ? 0 : 18),
            child: Semantics(
              selected: i == selected,
              button: true,
              child: Pressable(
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
                    child: Text(labels[i], style: PhloxText.sans(15, color: i == selected ? c.ink : c.muted)),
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
    final c = dark ? PhloxColors.dark : PhloxColors.of(context);
    return Semantics(
      button: onTap != null,
      label: '$label, $trailing',
      excludeSemantics: true,
      child: Pressable(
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
                  Text(label, style: PhloxText.mono(11, color: c.muted)),
                  Text(trailing, style: PhloxText.mono(11, color: c.muted)),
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
class PhloxSwitch extends StatelessWidget {
  const PhloxSwitch({super.key, required this.value, required this.onChanged, this.label});

  final bool value;
  final ValueChanged<bool> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return Semantics(
      toggled: value,
      label: label,
      child: Pressable(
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
      decoration: BoxDecoration(color: color ?? PhloxColors.of(context).ink, shape: BoxShape.circle),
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
      painter: _SlidersPainter(color ?? PhloxColors.of(context).muted),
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
        style: PhloxText.sans(32, weight: FontWeight.w500, color: color ?? PhloxColors.of(context).ink, letterSpacing: -0.64),
      ),
    );
  }
}

enum PhloxIconKind { back, more, heart, heartFilled, close, caretDown, center, play, notBackedUp, refresh }

/// Thin line icons from the designs (24-unit grid, 1.6 stroke), drawn
/// directly so they match the type instead of a stock icon font.
class PhloxIcon extends StatelessWidget {
  const PhloxIcon(this.kind, {super.key, this.color, this.size = 22});

  final PhloxIconKind kind;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.square(size), painter: _IconPainter(kind, color ?? PhloxColors.of(context).ink));
  }
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.kind, this.color);

  final PhloxIconKind kind;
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
      case PhloxIconKind.back:
        canvas.drawPath(Path()..moveTo(15, 5)..lineTo(8, 12)..lineTo(15, 19), stroke);
      case PhloxIconKind.play:
        canvas.drawPath(Path()..moveTo(8, 5.5)..lineTo(18.5, 12)..lineTo(8, 18.5)..close(), Paint()..color = color);
      case PhloxIconKind.notBackedUp:
        // An arrow up, waiting to go: only on this phone.
        canvas.drawPath(Path()..moveTo(12, 17)..lineTo(12, 6)..moveTo(7.5, 10.5)..lineTo(12, 6)..lineTo(16.5, 10.5), stroke);
        canvas.drawLine(const Offset(6, 20), const Offset(18, 20), stroke);
      case PhloxIconKind.center:
        // A small target: a ring with four ticks and a dot.
        canvas.drawCircle(const Offset(12, 12), 6, stroke);
        canvas.drawCircle(const Offset(12, 12), 1.6, Paint()..color = color);
        for (final (a, b) in const [(Offset(12, 2.5), Offset(12, 5.5)), (Offset(12, 18.5), Offset(12, 21.5)), (Offset(2.5, 12), Offset(5.5, 12)), (Offset(18.5, 12), Offset(21.5, 12))]) {
          canvas.drawLine(a, b, stroke);
        }
      case PhloxIconKind.refresh:
        // An open ring with an arrowhead at its end.
        canvas.drawArc(Rect.fromCircle(center: const Offset(12, 12), radius: 7), -pi / 3, pi * 1.65, false, stroke);
        canvas.drawPath(Path()..moveTo(15.2, 3.2)..lineTo(16.4, 6.6)..lineTo(12.9, 7.4), stroke);
      case PhloxIconKind.caretDown:
        canvas.drawPath(Path()..moveTo(7, 9.5)..lineTo(17, 9.5)..lineTo(12, 15.5)..close(), Paint()..color = color);
      case PhloxIconKind.close:
        canvas.drawLine(const Offset(6, 6), const Offset(18, 18), stroke);
        canvas.drawLine(const Offset(18, 6), const Offset(6, 18), stroke);
      case PhloxIconKind.more:
        final fill = Paint()..color = color;
        for (final x in [5.0, 12.0, 19.0]) {
          canvas.drawCircle(Offset(x, 12), 1.6, fill);
        }
      case PhloxIconKind.heart:
      case PhloxIconKind.heartFilled:
        // M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z
        final heart = Path()
          ..moveTo(12, 20)
          ..cubicTo(12, 20, 5, 15.6, 5, 10)
          ..arcToPoint(const Offset(12, 7.4), radius: const Radius.circular(4))
          ..arcToPoint(const Offset(19, 10), radius: const Radius.circular(4))
          ..cubicTo(19, 15.6, 12, 20, 12, 20)
          ..close();
        if (kind == PhloxIconKind.heartFilled) canvas.drawPath(heart, Paint()..color = color);
        canvas.drawPath(heart, stroke);
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.kind != kind || old.color != color;
}

/// "couldn't [what]. is your server reachable?": when a change to the server fails.
void showFailed(BuildContext context, String what) => showNote(context, "couldn't $what. is your server reachable?");

/// One choice in a sheet: its name, an optional line under it or count
/// beside it, and a dot when it's the current one.
class SheetOption extends StatelessWidget {
  const SheetOption({super.key, required this.text, required this.onTap, this.note, this.count, this.color, this.selected = false});

  final String text;
  final String? note;
  final String? count;
  final Color? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Pressable(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: note == null ? 52 : 58,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text, style: PhloxText.sans(17, color: color ?? c.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (note != null) Text(note!, style: PhloxText.mono(11, color: c.muted)),
                  ],
                ),
              ),
              if (count != null) Text(count!, style: PhloxText.mono(12, color: c.muted)),
              if (selected) Knot(size: 8, color: c.accent),
            ],
          ),
        ),
      ),
    );
  }
}

/// Disposes a sheet's text controller once the sheet has finished
/// closing: its field is still drawn during the closing animation.
void disposeAfterSheet(ChangeNotifier controller) => Future<void>.delayed(const Duration(seconds: 1), controller.dispose);

/// Top of a pushed screen: back arrow and a smaller title ("backup").
class SubpageHeader extends StatelessWidget {
  const SubpageHeader(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'back',
            excludeSemantics: true,
            child: Pressable(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).maybePop(),
              child: const SizedBox(width: 44, height: 44, child: Center(child: PhloxIcon(PhloxIconKind.back))),
            ),
          ),
          const SizedBox(width: 4),
          Semantics(header: true, child: Text(title, style: PhloxText.sans(22, weight: FontWeight.w500, color: c.ink))),
        ],
      ),
    );
  }
}

/// A small gray label above a group of rows ("server", "backup").
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.top = 22});

  final String text;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 2),
      child: Semantics(header: true, child: Text(text, style: PhloxText.mono(11, color: PhloxColors.of(context).muted))),
    );
  }
}

/// A settings row: a name on the left and a value, switch or button on
/// the right, with a hairline under it. Tappable when [onTap] is given.
class SettingRow extends StatelessWidget {
  const SettingRow({super.key, required this.title, this.titleColor, this.subtitle, this.value, this.valueColor, this.trailing, this.onTap, this.chevron = false, this.divider = true});

  final String title;
  final Color? titleColor;

  /// Mono note after the title ("1,982").
  final String? subtitle;
  final String? value;
  final Color? valueColor;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Adds " ›" after the value, for rows that open something.
  final bool chevron;

  /// The hairline under it; off for the last row of a group.
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final row = DecoratedBox(
      decoration: BoxDecoration(border: divider ? Border(bottom: BorderSide(color: c.line)) : null),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: title),
                  if (subtitle != null) TextSpan(text: '  $subtitle', style: PhloxText.mono(11, color: c.muted)),
                ]),
                style: PhloxText.sans(15, color: titleColor ?? c.ink),
              ),
            ),
            if (value != null)
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 210),
                  child: Text(
                    chevron ? '$value ›' : value!,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: PhloxText.mono(12, color: valueColor ?? c.muted),
                  ),
                ),
              ),
            ?trailing,
          ],
        ),
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      child: Pressable(behavior: HitTestBehavior.opaque, onTap: onTap, child: row),
    );
  }
}

/// Full-width outlined button ("pause backup", "test both").
class OutlineButton extends StatelessWidget {
  const OutlineButton({super.key, required this.label, required this.onTap, this.expand = true, this.busy = false});

  final String label;
  final VoidCallback? onTap;
  final bool expand;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Pressable(
        behavior: HitTestBehavior.opaque,
        onTap: busy ? null : onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 46),
          width: expand ? double.infinity : null,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(border: Border.all(color: onTap == null || busy ? c.line : c.ink), borderRadius: BorderRadius.circular(12)),
          alignment: Alignment.center,
          child: _ButtonLabel(label: label, busy: busy, style: PhloxText.sans(15, color: onTap == null || busy ? c.muted : c.ink)),
        ),
      ),
    );
  }
}

/// The big filled button at the bottom of a setup step ("continue").
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onTap, this.busy = false});

  final String label;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final on = onTap != null && !busy;
    return Semantics(
      button: true,
      enabled: on,
      child: Pressable(
        behavior: HitTestBehavior.opaque,
        onTap: on ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 54,
          decoration: BoxDecoration(color: on ? c.ink : c.line, borderRadius: BorderRadius.circular(14)),
          alignment: Alignment.center,
          child: _ButtonLabel(label: label, busy: busy, style: PhloxText.sans(16, weight: FontWeight.w500, color: on ? c.background : c.muted)),
        ),
      ),
    );
  }
}

/// A button's words, with a small spinner while what it started is going.
class _ButtonLabel extends StatelessWidget {
  const _ButtonLabel({required this.label, required this.busy, required this.style});

  final String label;
  final bool busy;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final text = Text(label, style: style);
    if (!busy) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 1.6, color: PhloxColors.of(context).accent)),
        const SizedBox(width: 10),
        text,
      ],
    );
  }
}

/// A text field with a single line under it, as in the designs.
class LineField extends StatelessWidget {
  const LineField({super.key, required this.controller, this.hint, this.mono = false, this.obscure = false, this.keyboardType, this.onSubmitted, this.autofocus = false, this.label, this.trailing});

  final TextEditingController controller;
  final String? hint;
  final bool mono;
  final bool obscure;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final String? label;

  /// At the end of the line, such as a "show" for a password.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final style = mono ? PhloxText.mono(15, color: c.ink) : PhloxText.sans(17, color: c.ink);
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.ink, width: 1.5))),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        autofocus: autofocus,
        autocorrect: false,
        enableSuggestions: !obscure && !mono,
        keyboardType: keyboardType,
        onSubmitted: onSubmitted,
        cursorColor: c.accent,
        style: style,
        decoration: InputDecoration(
          border: InputBorder.none,
          isCollapsed: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          hintText: hint,
          labelText: null,
          semanticCounterText: label,
          hintStyle: style.copyWith(color: c.dotLater),
          suffixIcon: trailing,
          suffixIconConstraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        ),
      ),
    );
  }
}

/// A password line with "show" / "hide" at its end.
class PasswordField extends StatefulWidget {
  const PasswordField({super.key, required this.controller, this.onSubmitted, this.label = 'password'});

  final TextEditingController controller;
  final ValueChanged<String>? onSubmitted;
  final String label;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  var _shown = false;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return LineField(
      controller: widget.controller,
      obscure: !_shown,
      label: widget.label,
      onSubmitted: widget.onSubmitted,
      trailing: Semantics(
        button: true,
        label: _shown ? 'hide password' : 'show password',
        excludeSemantics: true,
        child: Pressable(
          onTap: () => setState(() => _shown = !_shown),
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Align(widthFactor: 1, child: Text(_shown ? 'hide' : 'show', style: PhloxText.mono(12, color: c.muted))),
          ),
        ),
      ),
    );
  }
}

/// A small status dot and mono text ("connected at home · immich 3.4.2").
class StatusLine extends StatelessWidget {
  const StatusLine({super.key, required this.text, required this.ok});

  final String text;

  /// True good, false a problem, null still finding out.
  final bool? ok;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return Row(
      children: [
        Knot(size: 8, color: switch (ok) { true => c.accent, false => c.danger, null => c.muted }),
        const SizedBox(width: 8),
        Flexible(child: Text(text, style: PhloxText.mono(12, color: switch (ok) { true => c.ink, false => c.danger, null => c.muted }))),
      ],
    );
  }
}

/// A bottom sheet in the app's style: a small gray title, then content.
Future<T?> showPhloxSheet<T>(BuildContext context, {required String title, required WidgetBuilder builder}) {
  final c = PhloxColors.of(context);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: c.background,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: PhloxText.mono(11, color: c.muted)),
              const SizedBox(height: 8),
              builder(context),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Asks before something that can't be undone. Returns true to go ahead.
Future<bool> confirmDanger(BuildContext context, {required String title, required String text, required String button}) async {
  final c = PhloxColors.of(context);
  final sure = await showPhloxSheet<bool>(
    context,
    title: title,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(text, style: PhloxText.sans(15, color: c.ink).copyWith(height: 1.5)),
        const SizedBox(height: 18),
        Semantics(
          button: true,
          child: Pressable(
            onTap: () => Navigator.of(context).pop(true),
            child: Container(
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.danger, borderRadius: BorderRadius.circular(12)),
              child: Text(button, style: PhloxText.sans(16, weight: FontWeight.w500, color: c.background)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        OutlineButton(label: 'cancel', onTap: () => Navigator.of(context).pop(false)),
      ],
    ),
  );
  return sure ?? false;
}

/// A short note at the bottom of the screen ("restored"), with a button
/// such as "undo" when [action] is given. [long] keeps it up as long as
/// one with a button, for a note with more to read.
void showNote(BuildContext context, String text, {String? action, VoidCallback? onAction, bool long = false}) {
  final c = PhloxColors.of(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.ink,
      duration: Duration(seconds: action == null && !long ? 2 : 5),
      content: Text(text, style: PhloxText.mono(12, color: c.background)),
      action: action == null ? null : SnackBarAction(label: action, textColor: c.accent, onPressed: onAction ?? () {}),
    ));
}
