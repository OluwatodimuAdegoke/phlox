import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/icons/tabler_icons.dart';
import '../../core/theme/phlox_colors.dart';
import '../../core/icons/tabler_glyph.dart';
import '../../core/theme/phlox_theme.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../data/models.dart';
import '../../data/connection.dart';
import '../../data/providers.dart';
import 'helper_sheet.dart';
import '../../data/settings/settings.dart';
import '../graph/graph_view.dart';
import '../../core/widgets/pressable.dart';

Future<void> openSettings(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));

/// "http://192.168.1.20:2283" -> "192.168.1.20:2283".
String shortAddress(String a) => a.replaceFirst(RegExp(r'^https?://'), '');

/// Server, backup rules, graph and account.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PhloxColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final s = ref.watch(settingsProvider);
    final conn = ref.watch(connectionProvider);
    final email = ref.watch(signedInAsProvider).value;
    final showThread = ref.watch(showThreadProvider);
    void set(AppSettings Function(AppSettings s) change) => ref.read(settingsProvider.notifier).update(change);

    Widget toggle(String name, bool value, AppSettings Function(AppSettings s, bool on) change, {bool last = false}) => SettingRow(
          title: name,
          divider: !last,
          trailing: PhloxSwitch(label: name, value: value, onChanged: (on) => set((s) => change(s, on))),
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
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SettingsSection(
                      title: 'server',
                      icon: 'server',
                      summary: !conn.connected ? 'not connected' : (conn.place == Place.away ? 'away' : 'home'),
                      children: [
                        // Tap to look for the server again.
                        const _ServerLine(),
                        SettingRow(
                          title: 'home address',
                          value: s.homeAddress.isEmpty ? 'not set' : shortAddress(s.homeAddress),
                          chevron: true,
                          onTap: () => _editAddress(context, ref, home: true),
                        ),
                        SettingRow(
                          title: 'away address',
                          value: s.awayAddress.isEmpty ? 'not set' : shortAddress(s.awayAddress),
                          chevron: true,
                          divider: false,
                          onTap: () => _editAddress(context, ref, home: false),
                        ),
                      ],
                    ),
                    SettingsSection(
                      title: 'backup',
                      icon: 'cloud-upload',
                      summary: [s.wifiOnly ? 'wi-fi only' : 'any network', if (!s.backupVideos) 'no videos'].join(' · '),
                      children: [
                        toggle('wi-fi only', s.wifiOnly, (s, on) => s.copyWith(wifiOnly: on)),
                        toggle('only while charging', s.chargingOnly, (s, on) => s.copyWith(chargingOnly: on)),
                        toggle('back up videos', s.backupVideos, (s, on) => s.copyWith(backupVideos: on)),
                        if (s.backupVideos) toggle('videos on mobile data', s.videosOnMobileData, (s, on) => s.copyWith(videosOnMobileData: on)),
                        toggle('smaller files first', s.smallFirst, (s, on) => s.copyWith(smallFirst: on)),
                        toggle('photos already on phone', s.backupExisting, (s, on) => s.copyWith(backupExisting: on)),
                        toggle('tell me about problems', s.problemNotes, (s, on) => s.copyWith(problemNotes: on)),
                        SettingRow(
                          title: 'check for new photos',
                          value: everyLabel(s.checkEveryMinutes),
                          chevron: true,
                          divider: false,
                          onTap: () => _pickEvery(context, ref),
                        ),
                      ],
                    ),
                    SettingsSection(
                      title: 'sharing',
                      icon: 'share',
                      summary: s.shareWithoutLocation ? 'no location' : 'with location',
                      children: [
                        toggle('share without location', s.shareWithoutLocation, (s, on) => s.copyWith(shareWithoutLocation: on), last: true),
                      ],
                    ),
                    const _PermissionsSection(),
                    if (ref.watch(pictureStorageProvider) case final store?)
                      SettingsSection(
                        title: 'storage',
                        icon: 'database',
                        summary: '${_mb(ref.watch(pictureUsageProvider).value ?? 0)} saved',
                        children: [
                          SettingRow(
                            title: 'saved pictures',
                            value: '${_mb(ref.watch(pictureUsageProvider).value ?? 0)} of ${_mb(store.limit)}',
                          ),
                          SettingRow(
                            title: 'clear saved pictures',
                            titleColor: c.danger,
                            divider: false,
                            onTap: () async {
                              await store.clear();
                              ref.invalidate(pictureUsageProvider);
                              if (context.mounted) showNote(context, 'saved pictures cleared');
                            },
                          ),
                        ],
                      ),
                    SettingsSection(
                      title: 'graph',
                      icon: 'chart-dots-3',
                      // Off: nothing here asks the helper.
                      summary: !s.graphOn
                          ? 'off'
                          : switch (ref.watch(helperRunningProvider)) { AsyncData(value: true) => 'helper running', AsyncData(value: false) => 'helper not answering', AsyncData() => "can't reach your server", _ => 'checking…' },
                      summaryColor: !s.graphOn ? null : switch (ref.watch(helperRunningProvider)) { AsyncData(value: false) => c.danger, _ => null },
                      children: [
                        toggle('show the graph', s.graphOn, (s, on) => s.copyWith(graphOn: on), last: !s.graphOn),
                        if (s.graphOn) ...[
                        SettingRow(
                          title: 'graph helper',
                          value: switch (ref.watch(helperRunningProvider)) { AsyncData(value: true) => 'running', AsyncData(value: false) => 'not answering', AsyncData() => "can't reach your server", _ => 'checking…' },
                          valueColor: switch (ref.watch(helperRunningProvider)) { AsyncData(value: true) => c.accent, AsyncData(value: false) => c.danger, _ => c.muted },
                          chevron: ref.watch(helperGraphProvider) != null,
                          onTap: ref.watch(helperGraphProvider) == null
                              ? null
                              : () async {
                                  await showPhloxSheet<void>(context, title: 'graph helper', builder: (_) => const HelperSheet());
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
                            titleColor: placed == 0 ? c.muted : null,
                            divider: false,
                            value: placed == 0 ? 'none yet' : '$placed of ${photos.length} photos',
                          );
                        }),
                        ],
                      ],
                    ),
                    SettingsSection(
                      title: 'account',
                      icon: 'user-circle',
                      summary: email?.split('@').first ?? '—',
                      children: [
                        SettingRow(title: 'signed in as', value: email ?? '—'),
                        SettingRow(title: 'sign out', titleColor: c.danger, divider: false, onTap: () => _signOut(context, ref)),
                      ],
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
    final saved = await showPhloxSheet<String>(
      context,
      title: home ? 'home address' : 'away address',
      builder: (context) => _AddressEditor(controller: text, home: home),
    );
    disposeAfterSheet(text);
    if (saved == null) return;
    ref.read(settingsProvider.notifier).update((s) => home ? s.copyWith(homeAddress: saved) : s.copyWith(awayAddress: saved));
  }

  Future<void> _pickGrouping(BuildContext context, WidgetRef ref) async {
    final current = ref.read(showThreadProvider);
    final picked = await showPhloxSheet<bool>(
      context,
      title: 'group photos by',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (on, name, note) in [
            (false, 'content', 'what\'s in the photos'),
            (true, 'content · time', 'plus the dotted thread in date order'),
          ])
            SheetOption(text: name, note: note, selected: on == current, onTap: () => Navigator.of(context).pop(on)),
        ],
      ),
    );
    if (picked != null) ref.read(showThreadProvider.notifier).set(picked);
  }

  Future<void> _pickEvery(BuildContext context, WidgetRef ref) async {
    final current = ref.read(settingsProvider).checkEveryMinutes;
    final picked = await showPhloxSheet<int>(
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
            SheetOption(text: everyLabel(minutes), note: note, selected: minutes == current, onTap: () => Navigator.of(context).pop(minutes)),
        ],
      ),
    );
    if (picked != null) ref.read(settingsProvider.notifier).update((s) => s.copyWith(checkEveryMinutes: picked));
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final sure = await confirmDanger(
      context,
      title: 'sign out',
      text: 'Backup stops and this phone forgets its login and its copy of your library. Your photos stay on the Pi.',
      button: 'sign out',
    );
    if (!sure || !context.mounted) return;
    // Take what's needed before this screen closes.
    final settings = ref.read(settingsProvider.notifier);
    final connection = ref.read(connectionProvider.notifier);
    final address = ref.read(connectionProvider).address;
    final forget = ref.read(forgetAccountProvider);
    await ref.read(serverSourceProvider).signOut(address);
    // Nothing of this account stays on the phone.
    await forget();
    settings.update((s) => s.copyWith(account: ''));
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
    if (_busy) return;
    // The old answer goes, so a new one is seen to arrive even if it's the same.
    setState(() {
      _busy = true;
      _result = null;
    });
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
    final c = PhloxColors.of(context);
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
        Text(widget.home ? 'used on your home wi-fi' : 'used away from home · a vpn like tailscale, or https', style: PhloxText.mono(11, color: c.muted)),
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
                child: Pressable(
                  onTap: () => Navigator.of(context).pop(normalizeAddress(widget.controller.text)),
                  child: Container(
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(12)),
                    child: Text('save', style: PhloxText.sans(15, weight: FontWeight.w500, color: c.background)),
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

/// What Android allows Phlox: photos, notifications, running in the
/// background, and media management (null before Android 12).
typedef Permissions = ({MediaAccess photos, bool notifications, bool background, bool? manageMedia});

final permissionsProvider = FutureProvider<Permissions>((ref) async {
  final m = ref.watch(phoneMediaProvider);
  return (photos: await m.photoAccess(), notifications: await m.notificationsAllowed(), background: await m.backgroundAllowed(), manageMedia: await m.trashWithoutAsking());
});

/// Each permission, on or off. A tap asks Android for one that's off;
/// when Android won't ask (or it's on already), Phlox's page in Android's
/// settings opens. Read again on return from Android's pages.
class _PermissionsSection extends ConsumerStatefulWidget {
  const _PermissionsSection();

  @override
  ConsumerState<_PermissionsSection> createState() => _PermissionsSectionState();
}

class _PermissionsSectionState extends ConsumerState<_PermissionsSection> {
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: () => ref.invalidate(permissionsProvider));
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  /// Asks when it's off; Android's page when it's on or Android won't ask.
  Future<void> _tap(bool on, Future<bool> Function() ask) async {
    final m = ref.read(phoneMediaProvider);
    if (on || !await ask()) await m.openAppSettings();
    ref.invalidate(permissionsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(permissionsProvider).value;
    if (p == null) return const SizedBox.shrink();
    final m = ref.read(phoneMediaProvider);
    final off = [p.photos != MediaAccess.all, !p.notifications, !p.background, p.manageMedia == false].where((x) => x).length;
    String onOff(bool on) => on ? 'on' : 'off';
    return SettingsSection(
      title: 'permissions',
      icon: 'shield-check',
      summary: off == 0 ? 'all on' : '$off off',
      children: [
        SettingRow(
          title: 'photos and videos',
          value: switch (p.photos) { MediaAccess.all => 'all', MediaAccess.some => 'some', MediaAccess.no => 'off' },
          chevron: true,
          onTap: () => _tap(p.photos == MediaAccess.all, () async => await m.askPhotos() == MediaAccess.all),
        ),
        SettingRow(title: 'notifications', value: onOff(p.notifications), chevron: true, onTap: () => _tap(p.notifications, m.askNotifications)),
        SettingRow(
          title: 'run in the background',
          value: onOff(p.background),
          chevron: true,
          divider: p.manageMedia != null,
          onTap: () => _tap(p.background, m.askBackground),
        ),
        if (p.manageMedia case final manage?)
          SettingRow(
            title: 'manage media',
            subtitle: 'trash without asking',
            value: onOff(manage),
            chevron: true,
            divider: false,
            onTap: () async {
              await m.openTrashWithoutAsking();
              ref.invalidate(permissionsProvider);
            },
          ),
      ],
    );
  }
}

/// The server line; a tap checks the server again, and says so while it does.
class _ServerLine extends ConsumerStatefulWidget {
  const _ServerLine();

  @override
  ConsumerState<_ServerLine> createState() => _ServerLineState();
}

class _ServerLineState extends ConsumerState<_ServerLine> {
  bool _checking = false;

  Future<void> _check() async {
    if (_checking) return;
    setState(() => _checking = true);
    // At home the check takes a few ms: keep "checking" up long enough to see.
    await Future.wait([ref.read(connectionProvider.notifier).look(), Future<void>.delayed(const Duration(milliseconds: 600))]);
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    final conn = ref.watch(connectionProvider);
    return Pressable(
      behavior: HitTestBehavior.opaque,
      onTap: _check,
      child: SizedBox(height: 34, child: connectionLine(conn, checking: _checking)),
    );
  }
}

/// The server line: where Phlox is connected, or that it can't reach it.
Widget connectionLine(Connection conn, {bool checking = false}) {
  if (checking || (conn.looking && conn.connected)) return const StatusLine(text: 'checking your server…', ok: null);
  final check = conn.check;
  if (conn.connected && check != null) {
    final where = conn.place == Place.home ? 'home' : 'away';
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

/// A settings group that opens and closes: its name and a short summary;
/// tap to show its rows. Which are open is kept while Phlox runs.
class SettingsSection extends StatefulWidget {
  const SettingsSection({super.key, required this.title, required this.icon, required this.summary, required this.children, this.summaryColor});

  final String title;

  /// A Tabler icon's name.
  final String icon;
  final String summary;
  final Color? summaryColor;
  final List<Widget> children;

  static final _open = <String>{};

  @override
  State<SettingsSection> createState() => _SettingsSectionState();
}

class _SettingsSectionState extends State<SettingsSection> {
  late bool _open = SettingsSection._open.contains(widget.title);

  void _toggle() {
    setState(() => _open = !_open);
    if (_open) {
      SettingsSection._open.add(widget.title);
    } else {
      SettingsSection._open.remove(widget.title);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    // A card a shade off the page, in light and dark alike.
    final card = Color.alphaBlend(c.ink.withValues(alpha: 0.035), c.background);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.line.withValues(alpha: 0.6))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: _open,
              child: Pressable(
                behavior: HitTestBehavior.opaque,
                scale: 0.98,
                onTap: _toggle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: SizedBox(
                    height: 60,
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _open ? c.accent.withValues(alpha: 0.14) : c.line.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: TablerGlyph(tablerIcons[widget.icon] ?? tablerIcons['settings']!, size: 19, color: _open ? c.accent : c.ink),
                        ),
                        const SizedBox(width: 12),
                        Text(widget.title, style: PhloxText.sans(16, weight: FontWeight.w500, color: c.ink)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AnimatedOpacity(
                            opacity: _open ? 0 : 1,
                            duration: const Duration(milliseconds: 150),
                            child: Text(widget.summary, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: PhloxText.mono(12, color: widget.summaryColor ?? c.muted)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AnimatedRotation(
                          turns: _open ? 0.25 : 0,
                          duration: const Duration(milliseconds: 180),
                          child: TablerGlyph(tablerIcons['chevron-right']!, size: 18, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _open
                  ? Padding(
                      // Rows line up with the title, past the icon.
                      padding: const EdgeInsets.fromLTRB(60, 0, 14, 6),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.children),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}
