import 'dart:async';

import 'package:flutter/material.dart';

/// A picture that tries again by itself when it doesn't arrive: a photo
/// just uploaded has no thumbnail on the server yet, and a busy or briefly
/// unreachable server answers too late. Waits 3 s, 10 s, 30 s, then every
/// minute while it's on screen; the space behind it shows meanwhile.
class RetryImage extends StatefulWidget {
  const RetryImage({super.key, required this.image, this.fit = BoxFit.cover, this.fadeIn = false, this.waits = defaultWaits});

  final ImageProvider image;
  final BoxFit fit;

  /// Fades the picture in as it arrives.
  final bool fadeIn;

  /// How long to wait before each try again (the last repeats).
  final List<Duration> waits;

  static const defaultWaits = [Duration(seconds: 3), Duration(seconds: 10), Duration(seconds: 30), Duration(minutes: 1)];

  @override
  State<RetryImage> createState() => _RetryImageState();
}

class _RetryImageState extends State<RetryImage> {
  var _tries = 0;
  Timer? _again;

  /// A picture has shown: later ones swap in without fading (Flutter
  /// reports "no frame yet" while it still draws the old one, which would
  /// fade the tile out and back in).
  var _shown = false;

  @override
  void didUpdateWidget(RetryImage old) {
    super.didUpdateWidget(old);
    if (old.image != widget.image) {
      _again?.cancel();
      _again = null;
      _tries = 0;
    }
  }

  @override
  void dispose() {
    _again?.cancel();
    super.dispose();
  }

  void _failed() {
    if (_again != null || !mounted) return;
    final wait = widget.waits[_tries.clamp(0, widget.waits.length - 1)];
    _again = Timer(wait, () async {
      // Flutter keeps the failure for this picture: forget it, then ask again.
      await widget.image.evict();
      if (!mounted) return;
      setState(() {
        _again = null;
        _tries++;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Image(
      // A new key each try, so the image is asked for again.
      key: ValueKey(_tries),
      image: widget.image,
      fit: widget.fit,
      gaplessPlayback: true,
      errorBuilder: (context, error, stack) {
        _failed();
        return const SizedBox.shrink();
      },
      frameBuilder: widget.fadeIn
          ? (context, child, frame, sync) {
              if (sync || frame != null) _shown = true;
              return AnimatedOpacity(opacity: _shown ? 1 : 0, duration: const Duration(milliseconds: 200), child: child);
            }
          : null,
    );
  }
}
