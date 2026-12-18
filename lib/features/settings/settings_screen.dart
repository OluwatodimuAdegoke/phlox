import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/thread_colors.dart';
import '../../core/theme/thread_theme.dart';
import '../../core/widgets/thread_widgets.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/settings/settings.dart';
import '../graph/graph_view.dart';

Future<void> openSettings(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));

/// "http://byte.local:2283" -> "byte.local:2283".
String shortAddress(String a) => a.replaceFirst(RegExp(r'^https?://'), '');

/// Server, backup rules, graph and account.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ThreadColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final s = ref.watch(settingsProvider);
    final server = ref.watch(serverSourceProvider);
    final backup = ref.watch(backupStatusProvider);
    final showThread = ref.watch(showThreadProvider);
    void set(AppSettings Function(AppSettings s) change) => ref.read(settingsProvider.notifier).update(change);

    Widget toggle(String name, bool value, AppSettings Function(AppSettings s, bool on) change) => SettingRow(
          title: name,
          trailing: ThreadSwitch(label: name, value: value, onChanged: (on) => set((s) => change(s, on))),
        );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: c.background,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              const SubpageHeader('settings'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionLabel('server', top: 18),
                    SizedBox(height: 34, child: StatusLine(text: 'connected at ${backup.place} · immich ${server.version}', ok: true)),
                    SettingRow(
                      title: 'home address',
                      value: s.homeAddress.isEmpty ? 'not set' : shortAddress(s.homeAddress),
                      chevron: true,
                      onTap: () => _editAddress(context, ref, home: true),
                    ),
                    SettingRow(
                      title: 'away address',
                      value: s.awayAddress.isEmpty ? 'not set' : 'tailscale · ${shortAddress(s.awayAddress)}',
                      chevron: true,
                      onTap: () => _editAddress(context, ref, home: false),
                    ),
                    const SectionLabel('backup'),
                    toggle('wi-fi only', s.wifiOnly, (s, on) => s.copyWith(wifiOnly: on)),
                    toggle('only while charging', s.chargingOnly, (s, on) => s.copyWith(chargingOnly: on)),
                    toggle('videos on mobile data', s.videosOnMobileData, (s, on) => s.copyWith(videosOnMobileData: on)),
                    toggle('back up photos already on phone', s.backupExisting, (s, on) => s.copyWith(backupExisting: on)),
                    const SectionLabel('graph'),
                    SettingRow(
                      title: 'graph helper on the pi',
                      value: server.helperRunning ? 'running' : 'not answering',
                      valueColor: server.helperRunning ? c.accent : c.danger,
                    ),
                    SettingRow(
                      title: 'group photos by',
                      value: showThread ? 'content · time' : 'content',
                      chevron: true,
                      onTap: () => _pickGrouping(context, ref),
                    ),
                    SettingRow(title: 'location', titleColor: c.muted, value: 'no locations yet'),
                    const SectionLabel('account'),
                    const SettingRow(title: 'api key', value: 'saved on this phone'),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Semantics(
                        button: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _signOut(context, ref),
                          child: SizedBox(height: 48, child: Align(alignment: Alignment.centerLeft, widthFactor: 1, child: Text('sign out', style: ThreadText.sans(15, color: c.danger)))),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editAddress(BuildContext context, WidgetRef ref, {required bool home}) async {
    final s = ref.read(settingsProvider);
    final text = TextEditingController(text: home ? s.homeAddress : s.awayAddress);
    final saved = await showThreadSheet<String>(
      context,
      title: home ? 'home address' : 'away address',
      builder: (context) => _AddressEditor(controller: text, home: home),
    );
    text.dispose();
    if (saved == null) return;
    ref.read(settingsProvider.notifier).update((s) => home ? s.copyWith(homeAddress: saved) : s.copyWith(awayAddress: saved));
  }

  Future<void> _pickGrouping(BuildContext context, WidgetRef ref) async {
    final c = ThreadColors.of(context);
    final current = ref.read(showThreadProvider);
    final picked = await showThreadSheet<bool>(
      context,
      title: 'group photos by',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (on, name, note) in [
            (false, 'content', 'what\'s in the photos'),
            (true, 'content · time', 'plus the dotted thread in date order'),
          ])
            Semantics(
              button: true,
              selected: on == current,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).pop(on),
                child: SizedBox(
                  height: 58,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: ThreadText.sans(17, color: c.ink)),
                            Text(note, style: ThreadText.mono(11, color: c.muted)),
                          ],
                        ),
                      ),
                      if (on == current) Knot(size: 8, color: c.accent),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (picked != null) ref.read(showThreadProvider.notifier).set(picked);
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final c = ThreadColors.of(context);
    final sure = await showThreadSheet<bool>(
      context,
      title: 'sign out',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Backup stops and the api key is removed from this phone. Your photos stay on the Pi.',
            style: ThreadText.sans(15, color: c.ink).copyWith(height: 1.5),
          ),
          const SizedBox(height: 18),
          Semantics(
            button: true,
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(true),
              child: Container(
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.danger, borderRadius: BorderRadius.circular(12)),
                child: Text('sign out', style: ThreadText.sans(16, weight: FontWeight.w500, color: c.background)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          OutlineButton(label: 'cancel', onTap: () => Navigator.of(context).pop(false)),
        ],
      ),
    );
    if (sure != true || !context.mounted) return;
    // Take what's needed before this screen closes.
    final settings = ref.read(settingsProvider.notifier);
    Navigator.of(context).popUntil((r) => r.isFirst);
    settings.update((s) => s.copyWith(setupDone: false));
  }
}

/// A bottom sheet in the app's style: a small gray title, then content.
Future<T?> showThreadSheet<T>(BuildContext context, {required String title, required WidgetBuilder builder}) {
  final c = ThreadColors.of(context);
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
              Text(title, style: ThreadText.mono(11, color: c.muted)),
              const SizedBox(height: 8),
              builder(context),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AddressEditor extends ConsumerStatefulWidget {
  const _AddressEditor({required this.controller, required this.home});

  final TextEditingController controller;
  final bool home;

  @override
  ConsumerState<_AddressEditor> createState() => _AddressEditorState();
}

class _AddressEditorState extends ConsumerState<_AddressEditor> {
  String? _result;
  var _ok = false;
  var _busy = false;

  Future<void> _test() async {
    setState(() => _busy = true);
    final r = await ref.read(serverSourceProvider).check(widget.controller.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _ok = r.ok;
      _result = r.ok ? 'immich ${r.version} · ${r.millis} ms' : r.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = ThreadColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        LineField(
          controller: widget.controller,
          mono: true,
          autofocus: true,
          keyboardType: TextInputType.url,
          hint: widget.home ? 'http://byte.local:2283' : 'http://byte:2283',
          onSubmitted: (_) => _test(),
        ),
        const SizedBox(height: 6),
        Text(widget.home ? 'used on your home wi-fi' : 'your tailscale address · tailscale must be on', style: ThreadText.mono(11, color: c.muted)),
        if (_result != null) ...[
          const SizedBox(height: 12),
          StatusLine(text: _result!, ok: _ok),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(child: OutlineButton(label: 'test', busy: _busy, onTap: _test)),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                button: true,
                child: GestureDetector(
                  onTap: () => Navigator.of(context).pop(normalizeAddress(widget.controller.text)),
                  child: Container(
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(12)),
                    child: Text('save', style: ThreadText.sans(15, weight: FontWeight.w500, color: c.background)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
