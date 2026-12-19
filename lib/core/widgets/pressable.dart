import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Something to tap that shows it was tapped: it dims while the finger is
/// down and gives a light tick, so a press never goes unnoticed, even when
/// what it starts takes a moment.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.behavior = HitTestBehavior.opaque, this.dim = 0.45});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final HitTestBehavior behavior;

  /// How see-through it gets while pressed.
  final double dim;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  var _down = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return GestureDetector(
      behavior: widget.behavior,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTapCancel: enabled ? () => _set(false) : null,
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
      child: AnimatedOpacity(
        opacity: _down ? 1 - widget.dim : 1,
        // Quick to dim, a touch slower to come back, so a short tap still shows.
        duration: Duration(milliseconds: _down ? 40 : 160),
        child: widget.child,
      ),
    );
  }
}
