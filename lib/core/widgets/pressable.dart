import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Something to tap that shows it was tapped: it sinks in (a little
/// smaller and dimmer) the moment the finger touches, and gives a light
/// tick, so a press never goes unnoticed, even when
/// what it starts takes a moment.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.behavior = HitTestBehavior.opaque, this.dim = 0.3, this.scale = 0.96});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final HitTestBehavior behavior;

  /// How see-through it gets while pressed.
  final double dim;

  /// How much smaller it gets while pressed (1: not at all).
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  var _down = false;
  Offset? _start;
  DateTime? _since;

  void _set(bool down) {
    if (_down == down || !mounted) return;
    if (down) {
      _since = DateTime.now();
      setState(() => _down = true);
      return;
    }
    // Held pressed long enough to see, even for the quickest tap.
    final shown = DateTime.now().difference(_since ?? DateTime.now());
    const least = Duration(milliseconds: 110);
    if (shown >= least) {
      setState(() => _down = false);
    } else {
      Future<void>.delayed(least - shown, () {
        if (mounted) setState(() => _down = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    // The raw touch, not the tap: inside something that scrolls, a tap is
    // only known about 100 ms in, which made quick taps look ignored. A
    // finger that moves (a scroll) lets go of the press.
    return Listener(
      behavior: widget.behavior,
      onPointerDown: enabled
          ? (e) {
              _start = e.position;
              _set(true);
            }
          : null,
      onPointerMove: enabled
          ? (e) {
              if (_start != null && (e.position - _start!).distance > kTouchSlop) {
                _start = null;
                _set(false);
              }
            }
          : null,
      onPointerUp: enabled ? (_) => _set(false) : null,
      onPointerCancel: enabled ? (_) => _set(false) : null,
      child: GestureDetector(
        behavior: widget.behavior,
        onTap: widget.onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                _set(false);
                HapticFeedback.mediumImpact();
                widget.onLongPress!();
              },
        // Pressed: a little smaller and dimmer, like it's pushed in; back
        // with a slight spring.
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: Duration(milliseconds: _down ? 60 : 220),
          curve: _down ? Curves.easeOut : Curves.easeOutBack,
          child: AnimatedOpacity(
            opacity: _down ? 1 - widget.dim : 1,
            duration: Duration(milliseconds: _down ? 60 : 200),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
