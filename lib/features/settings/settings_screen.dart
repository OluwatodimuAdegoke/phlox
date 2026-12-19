import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/thread_colors.dart';
import '../../core/theme/thread_theme.dart';
import '../../core/widgets/thread_widgets.dart';
import '../../data/models.dart';
import '../../data/connection.dart';
import '../../data/providers.dart';
import 'helper_sheet.dart';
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
    final conn = ref.watch(connectionProvider);
    final email = ref.watch(signedInAsProvider).value;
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
                    // Tap to look for the server again.
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => ref.read(connectionProvider.notifier).look(),
                      child: SizedBox(height: 34, child: connectionLine(conn)),
                    ),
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
                    SettingRow(
                      title: 'check for new photos',
                      subtitle: 'with thread closed, besides right after a new photo',
                      value: everyLabel(s.checkEveryMinutes),
                      chevron: true,
                      onTap: () => _pickEvery(context, ref),
                    ),
                    if (ref.watch(pictureStorageProvider) case final store?) ...[
                      const SectionLabel('storage'),
                      SettingRow(
                        title: 'saved pictures',
                        subtitle: 'from the pi, so scrolling back is quick',
                        value: '${_mb(ref.watch(pictureUsageProvider).value ?? 0)} of ${_mb(store.limit)}',
                        chevron: true,
                        onTap: () async {
                          await store.clear();
                          ref.invalidate(pictureUsageProvider);
                          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('saved pictures cleared')));
                        },
                      ),
                    ],
                    const SectionLabel('graph'),
                    SettingRow(
                      title: 'graph helper on the pi',
                      value: switch (ref.watch(helperRunningProvider)) { AsyncData(value: true) => 'running', AsyncData(value: false) => 'not answering', AsyncData() => "can't reach the pi", _ => 'checking…' },
                      valueColor: switch (ref.watch(helperRunningProvider)) { AsyncData(value: true) => c.accent, AsyncData(value: false) => c.danger, _ => c.muted },
                      chevron: ref.watch(helperGraphProvider) != null,
                      onTap: ref.watch(helperGraphProvider) == null
                          ? null
                          : () async {
                              await showThreadSheet<void>(context, title: 'graph helper on the pi', builder: (_) => const HelperSheet());
                              ref.invalidate(helperRunningProvider);
                            },
                    ),
                    SettingRow(
                      title: 'group photos by',
                      value: showThread ? 'content · time' : 'content',
                      chevron: true,
                      onTap: () => _pickGrouping(context, ref),
                    ),
                    Builder(builder: (context) {
                      final photos = ref.watch(photosProvider).value ?? const [];
                      final placed = photos.where((p) => p.place != null).length;
                      return SettingRow(
                        title: 'location',
                        subtitle: placed == 0 ? null : 'names clusters and links photos from the same spot',
                        titleColor: placed == 0 ? c.muted : null,
                        value: placed == 0 ? 'no locations yet' : '$placed of ${photos.length} photos',
                      );
                    }),
                    const SectionLabel('account'),
                    SettingRow(title: 'signed in as', value: email ?? '—'),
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

  Future<void> _pickEvery(BuildContext context, WidgetRef ref) async {
    final c = ThreadColors.of(context);
    final current = ref.read(settingsProvider).checkEveryMinutes;
    final picked = await showThreadSheet<int>(
      context,
      title: 'check for new photos',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (minutes, note) in [
            (15, "android's shortest · catches a missed photo soonest"),
            (60, 'the default · light on the battery'),
            (360, 'lightest · a missed photo can wait a while'),
          ])
            Semantics(
              button: true,
              selected: minutes == current,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).pop(minutes),
                child: SizedBox(
                  height: 58,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(everyLabel(minutes), style: ThreadText.sans(17, color: c.ink)),
                            Text(note, style: ThreadText.mono(11, color: c.muted)),
                          ],
                        ),
                      ),
                      if (minutes == current) Knot(size: 8, color: c.accent),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (picked != null) ref.read(settingsProvider.notifier).update((s) => s.copyWith(checkEveryMinutes: picked));
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final sure = await confirmDanger(
      context,
      title: 'sign out',
      text: 'Backup stops and this phone forgets its login. Your photos stay on the Pi.',
      button: 'sign out',
    );
    if (!sure || !context.mounted) return;
    // Take what's needed before this screen closes.
    final settings = ref.read(settingsProvider.notifier);
    final connection = ref.read(connectionProvider.notifier);
    final address = ref.read(connectionProvider).address;
    await ref.read(serverSourceProvider).signOut(address);
    ref.invalidate(signedInAsProvider);
    if (!context.mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    connection.signedOut();
    settings.update((s) => s.copyWith(setupDone: false));
  }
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
          hint: widget.home ? '192.168.1.20:2283' : '100.64.0.1:2283',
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

/// The server line: where Thread is connected, or that it can't reach it.
Widget connectionLine(Connection conn) {
  final check = conn.check;
  if (conn.connected && check != null) {
    final where = conn.place == Place.home ? 'home' : 'away · tailscale';
    return StatusLine(text: 'connected at $where · immich ${check.version} · ${check.millis} ms', ok: true);
  }
  if (conn.looking) return const StatusLine(text: 'looking for your server…', ok: null);
  return const StatusLine(text: "can't reach your server · tap to try again", ok: false);
}

/// "every 15 min", "every hour", "every 6 hours".
String everyLabel(int minutes) => minutes < 60
    ? 'every $minutes min'
    : minutes == 60
        ? 'every hour'
        : 'every ${minutes ~/ 60} hours';

String _mb(int bytes) => '${(bytes / 1e6).round()}\u00A0mb';
