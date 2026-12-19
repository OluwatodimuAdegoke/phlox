import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/thread_colors.dart';
import '../../core/theme/thread_theme.dart';
import '../../data/library/helper_graph.dart';
import '../../data/providers.dart';

/// The graph helper's status, with "rebuild graph now": what a web page
/// would show, without one.
class HelperSheet extends ConsumerStatefulWidget {
  const HelperSheet({super.key});

  @override
  ConsumerState<HelperSheet> createState() => _HelperSheetState();
}

class _HelperSheetState extends ConsumerState<HelperSheet> {
  HelperStatus? _status;
  String? _problem;
  bool _asked = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final helper = ref.read(helperGraphProvider);
    if (helper == null) return;
    try {
      final s = await helper.status();
      if (!mounted) return;
      final wasBuilding = _status?.building ?? _asked;
      setState(() {
        _status = s;
        _problem = null;
      });
      if (s.building) {
        _poll ??= Timer.periodic(const Duration(seconds: 3), (_) => _load());
      } else {
        _poll?.cancel();
        _poll = null;
        // A new graph: draw it.
        if (wasBuilding) ref.invalidate(graphProvider);
      }
    } on GraphProblem catch (e) {
      if (mounted) setState(() => _problem = e.message);
    }
  }

  Future<void> _rebuild() async {
    final helper = ref.read(helperGraphProvider);
    if (helper == null) return;
    setState(() => _asked = true);
    try {
      await helper.rebuild();
      await Future<void>.delayed(const Duration(milliseconds: 600));
      await _load();
    } on GraphProblem catch (e) {
      if (mounted) setState(() => _problem = e.message);
    }
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inSeconds < 90) return 'just now';
    if (d.inMinutes < 90) return '${d.inMinutes} min ago';
    if (d.inHours < 36) return '${d.inHours} h ago';
    return '${d.inDays} days ago';
  }

  @override
  Widget build(BuildContext context) {
    final c = ThreadColors.of(context);
    final s = _status;
    Widget row(String k, String v, {Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Expanded(child: Text(k, style: ThreadText.mono(12, color: c.muted))),
            Text(v, style: ThreadText.mono(12, color: color ?? c.ink)),
          ]),
        );
    final building = s?.building == true;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_problem != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_problem!, style: ThreadText.mono(12, color: c.danger))),
        if (s == null && _problem == null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('asking the helper…', style: ThreadText.mono(12, color: c.muted))),
        if (s != null) ...[
          row("immich's database", s.ok ? 'ok' : 'problem', color: s.ok ? c.accent : c.danger),
          if (s.problem != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.problem!, style: ThreadText.mono(11, color: c.danger))),
          row('your graph', building ? 'building…' : (s.builtAt == null ? 'not built yet' : 'built ${_ago(s.builtAt!)}')),
          if (s.photos != null) row('photos · clusters · links', '${s.photos} · ${s.clusters} · ${s.links}'),
          if (s.lastError != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('last build failed: ${s.lastError}', style: ThreadText.mono(11, color: c.danger))),
          row('helper', 'v${s.version}'),
        ],
        const SizedBox(height: 14),
        Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: building || s == null ? null : _rebuild,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: building || s == null ? c.line : c.accent, borderRadius: BorderRadius.circular(10)),
              child: Text(building ? 'building…' : 'rebuild graph now', style: ThreadText.sans(15, weight: FontWeight.w500, color: building || s == null ? c.muted : c.onAccent)),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text('it also rebuilds by itself a few minutes after new photos.', textAlign: TextAlign.center, style: ThreadText.mono(11, color: c.muted)),
      ],
    );
  }
}
