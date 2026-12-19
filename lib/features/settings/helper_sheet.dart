import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/phlox_colors.dart';
import '../../core/theme/phlox_theme.dart';
import '../../data/library/helper_graph.dart';
import '../../data/providers.dart';
import '../../data/settings/settings.dart';
import '../../core/widgets/pressable.dart';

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
  TextEditingController? _port;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _port?.dispose();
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

  /// While "rebuild graph now" works, and a moment after it's done.
  bool _working = false;
  bool _rebuilt = false;

  Future<void> _rebuild() async {
    final helper = ref.read(helperGraphProvider);
    if (helper == null || _working) return;
    setState(() {
      _asked = true;
      _working = true;
      _rebuilt = false;
      _problem = null;
    });
    try {
      // Usually done in a second or two: the button shows it all along.
      await helper.rebuildAndWait(every: const Duration(seconds: 1), tries: 90);
      ref.invalidate(graphProvider);
      await _load();
      if (!mounted) return;
      setState(() => _rebuilt = true);
      Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _rebuilt = false);
      });
    } on GraphProblem catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _savePort() {
    final n = int.tryParse(_port?.text.trim() ?? '');
    if (n == null || n <= 0 || n >= 65536) return;
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(helperPort: n));
    final old = _port;
    setState(() {
      _port = null;
      _status = null;
      _problem = null;
    });
    // After this frame: its field is still on screen until then.
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    ref.invalidate(graphProvider);
    _load();
  }

  Widget _portRow(PhloxColors c) {
    final port = ref.watch(settingsProvider.select((s) => s.helperPort));
    final edit = _port;
    if (edit == null) {
      return Pressable(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _port = TextEditingController(text: '$port')),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Expanded(child: Text('port', style: PhloxText.mono(12, color: c.muted))),
            Text('$port ›', style: PhloxText.mono(12, color: c.ink)),
          ]),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(child: Text('port', style: PhloxText.mono(12, color: c.muted))),
        SizedBox(
          width: 90,
          child: TextField(
            controller: edit,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.end,
            onSubmitted: (_) => _savePort(),
            style: PhloxText.mono(14, color: c.ink),
            cursorColor: c.accent,
            decoration: const InputDecoration(isDense: true, border: InputBorder.none),
          ),
        ),
        Pressable(
          behavior: HitTestBehavior.opaque,
          onTap: _savePort,
          child: Padding(padding: const EdgeInsets.only(left: 12), child: Text('save', style: PhloxText.mono(12, color: c.accent))),
        ),
      ]),
    );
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
    final c = PhloxColors.of(context);
    final s = _status;
    Widget row(String k, String v, {Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            Expanded(child: Text(k, style: PhloxText.mono(12, color: c.muted))),
            Text(v, style: PhloxText.mono(12, color: color ?? c.ink)),
          ]),
        );
    final building = _working || s?.building == true;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_problem != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(_problem!, style: PhloxText.mono(12, color: c.danger))),
        if (s == null && _problem == null) Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text('asking the helper…', style: PhloxText.mono(12, color: c.muted))),
        _portRow(c),
        if (s != null) ...[
          row("immich's database", s.ok ? 'ok' : 'problem', color: s.ok ? c.accent : c.danger),
          if (s.problem != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.problem!, style: PhloxText.mono(11, color: c.danger))),
          row('your graph', building ? 'building…' : (s.builtAt == null ? 'not built yet' : 'built ${_ago(s.builtAt!)}')),
          if (s.photos != null) row('photos · clusters · links', '${s.photos} · ${s.clusters} · ${s.links}'),
          if (s.lastError != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s.lastError!, style: PhloxText.mono(11, color: c.danger))),
          row('helper', 'v${s.version}'),
        ],
        const SizedBox(height: 14),
        Semantics(
          button: true,
          child: Pressable(
            behavior: HitTestBehavior.opaque,
            onTap: building || s == null ? null : _rebuild,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: building || s == null ? c.line : c.accent, borderRadius: BorderRadius.circular(10)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    building ? 'building…' : (_rebuilt ? 'graph rebuilt ✓' : 'rebuild graph now'),
                    style: PhloxText.sans(15, weight: FontWeight.w500, color: building || s == null ? c.muted : c.onAccent),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text("the port is the helper's HELPER_PORT, on the same address as immich.", textAlign: TextAlign.center, style: PhloxText.mono(11, color: c.muted)),
      ],
    );
  }
}
