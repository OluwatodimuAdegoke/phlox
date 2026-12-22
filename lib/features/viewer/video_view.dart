import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';

import '../../core/theme/phlox_theme.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';

/// Plays a video full screen: tap to pause or play, with a thin progress
/// line along the bottom. Clear until it's ready (the viewer shows the
/// picture underneath), then covers it.
class VideoView extends ConsumerStatefulWidget {
  const VideoView({super.key, required this.video});

  final Photo video;

  @override
  ConsumerState<VideoView> createState() => _VideoViewState();
}

class _VideoViewState extends ConsumerState<VideoView> {
  VideoPlayerController? _player;
  String? _problem;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final source = await ref.read(videoSourceProvider)(widget.video);
      if (!mounted) return;
      if (source == null) {
        setState(() => _problem = "can't reach the server");
        return;
      }
      final player = source.isFile
          ? VideoPlayerController.file(File(source.uri.toFilePath()))
          : VideoPlayerController.networkUrl(source.uri, httpHeaders: source.headers);
      _player = player;
      await player.initialize();
      await player.setLooping(true);
      await player.play();
      if (mounted) setState(() {});
    } on Object {
      if (mounted) setState(() => _problem = "this video won't play");
    }
  }

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  void _toggle() {
    final p = _player;
    if (p == null || !p.value.isInitialized) return;
    p.value.isPlaying ? p.pause() : p.play();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = _player;
    final ready = p != null && p.value.isInitialized;
    return GestureDetector(
      // Clear before it's ready, but still takes the taps, as before.
      behavior: HitTestBehavior.opaque,
      onTap: _toggle,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (ready) ColoredBox(color: Colors.black, child: Center(child: AspectRatio(aspectRatio: p.value.aspectRatio, child: VideoPlayer(p)))),
          if (!ready && _problem == null) const Center(child: SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))),
          if (_problem != null) Center(child: Text(_problem!, style: PhloxText.mono(12, color: Colors.white))),
          if (ready)
            ValueListenableBuilder(
              valueListenable: p,
              builder: (context, v, _) => Stack(children: [
                if (!v.isPlaying) const Center(child: PhloxIcon(PhloxIconKind.play, size: 44, color: Colors.white)),
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: MediaQuery.paddingOf(context).bottom + 24,
                  child: VideoProgressIndicator(p, allowScrubbing: true, colors: const VideoProgressColors(playedColor: Colors.white, bufferedColor: Colors.white38, backgroundColor: Colors.white12)),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}
