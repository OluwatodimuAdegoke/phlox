import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

import '../../core/icons/tabler_glyph.dart';
import '../../core/icons/tabler_icons.dart';
import '../../core/theme/phlox_colors.dart';
import '../../core/theme/phlox_theme.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../core/widgets/pressable.dart';
import '../../data/connection.dart';
import '../../data/immich/net_rules.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/settings/settings.dart';
import 'settings_screen.dart' show sectionIndent;

/// Where each locked address's Wi-Fi lock stands now, by address, looked
/// at again whenever Phlox looks for the server.
final addressLocksProvider = FutureProvider.autoDispose<Map<String, WifiLockState>>((ref) async {
  ref.watch(connectionProvider.select((c) => (c.address, c.looking)));
  final addresses = ref.watch(settingsProvider.select((s) => s.addresses));
  final guard = ref.read(netGuardProvider);
  // By address, not by place: a reorder doesn't move them to another row.
  return {for (final a in addresses) if (a.lock != null) a.url: await guard.lockState(a.lock!)};
});

void _setAddresses(WidgetRef ref, List<ServerAddress> Function(List<ServerAddress> now) change) =>
    ref.read(settingsProvider.notifier).update((s) => s.copyWith(addresses: change([...s.addresses])));

/// The server's addresses in settings: one row each (tap to edit it),
/// a row to allow location when a lock can't be checked, and one to add
/// another.
class AddressRows extends ConsumerWidget {
  const AddressRows({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = PhloxColors.of(context);
    final addresses = ref.watch(settingsProvider.select((s) => s.addresses));
    final conn = ref.watch(connectionProvider);
    final locks = ref.watch(addressLocksProvider).value ?? const {};
    final movable = addresses.length > 1;
    Widget item(int i) {
      final a = addresses[i];
      final state = locks[a.url];
      // The address in use by its text: right away after a reorder too.
      final inUse = conn.address == a.url;
      final fix = switch (state) {
        WifiLockState.noPermission => ('allow location', 'allow'),
        WifiLockState.notPrecise => ('allow precise location', 'allow'),
        WifiLockState.locationOff => ('turn on location', 'open'),
        _ => null,
      };
      return Column(
        // Addresses are kept unique (see _edit), so each is its own key.
        key: ValueKey(a.url),
        mainAxisSize: MainAxisSize.min,
        children: [
          _AddressRow(
            address: shortAddress(a.url),
            note: [
              if (inUse) 'in use',
              a.lock == null ? 'anywhere' : 'only on ${a.lock!.name}',
            ].join(' · '),
            inUse: inUse,
            grip: movable ? i : null,
            onTap: () => _edit(context, ref, i),
          ),
          if (a.lock != null && fix != null)
            Padding(
              padding: const EdgeInsets.only(left: sectionIndent),
              child: SettingRow(
                title: fix.$1,
                subtitle: 'android only tells phlox the wi-fi name with precise location on. phlox doesn\'t read where you are',
                trailing: _SmallAction(text: fix.$2, onTap: () => _fixLocation(context, ref)),
              ),
            ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          padding: EdgeInsets.zero,
          proxyDecorator: (child, _, _) => Material(color: c.background, elevation: 3, shadowColor: c.ink.withValues(alpha: 0.25), child: child),
          onReorderItem: (from, to) {
            if (to == from) return;
            _setAddresses(ref, (l) => l..insert(to, l.removeAt(from)));
          },
          children: [for (var i = 0; i < addresses.length; i++) item(i)],
        ),
        Padding(
          padding: const EdgeInsets.only(left: sectionIndent),
          child: SettingRow(title: '+  add an address', divider: false, onTap: () => _edit(context, ref, null)),
        ),
      ],
    );
  }
}

/// One address: a grip to drag it (press and move: it moves at once),
/// the address, and under it whether it's in use and where it's used. The
/// rest of the row opens it to edit, and scrolls the page.
class _AddressRow extends StatelessWidget {
  const _AddressRow({required this.address, required this.note, required this.inUse, required this.grip, required this.onTap});

  final String address;
  final String note;
  final bool inUse;

  /// Its place in the list, for dragging; null when it's the only one.
  final int? grip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return Semantics(
      button: true,
      child: Pressable(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              // Under the section's icon, so the address lines up with its title.
              SizedBox(
                width: sectionIndent,
                height: 56,
                child: grip == null
                    ? null
                    : ReorderableDragStartListener(
                        index: grip!,
                        child: Semantics(
                          label: 'drag to move $address',
                          // The whole column takes the press, not just the dots.
                          child: Container(
                            color: const Color(0x00000000),
                            padding: const EdgeInsets.only(right: 12),
                            alignment: Alignment.center,
                            child: TablerGlyph(tablerIcons['grip-vertical']!, size: 18, color: c.muted),
                          ),
                        ),
                      ),
              ),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                  child: Row(
                    children: [
                      Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(address, maxLines: 1, overflow: TextOverflow.ellipsis, style: PhloxText.sans(15, color: c.ink)),
                        const SizedBox(height: 2),
                        Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: PhloxText.mono(11, color: inUse ? c.accent : c.muted)),
                      ],
                    ),
                  ),
                ),
                      Padding(padding: const EdgeInsets.only(left: 8), child: Text('›', style: PhloxText.mono(12, color: c.muted))),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallAction extends StatelessWidget {
  const _SmallAction({required this.text, required this.onTap, this.color});
  final String text;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return Semantics(
      button: true,
      child: Pressable(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10), child: Text(text, style: PhloxText.mono(12, color: color ?? c.accent))),
      ),
    );
  }
}

/// Gets Phlox what Android needs before it says the Wi-Fi's name: precise
/// location allowed (asking again upgrades approximate to precise) and
/// location turned on. Then looks for the server again.
Future<WifiNetwork?> _fixLocation(BuildContext context, WidgetRef ref) async {
  final wifi = ref.read(netGuardProvider).wifi;
  var now = await wifi.now();
  if (now?.why == WifiHidden.permission || now?.why == WifiHidden.precise) {
    final status = await ph.Permission.locationWhenInUse.request();
    if (status.isPermanentlyDenied && context.mounted) {
      showNote(context, 'allow precise location for phlox in android\'s settings', action: 'settings', onAction: ph.openAppSettings);
    }
    now = await wifi.now();
  }
  if (now?.why == WifiHidden.off) {
    // Back from Android's settings, Phlox looks again (main.dart).
    await AndroidWifi.openLocationSettings();
  }
  ref.invalidate(addressLocksProvider);
  unawaited(ref.read(connectionProvider.notifier).look());
  return now;
}

/// What an address's sheet ends with: the address and its lock to save,
/// or remove it.
typedef _Edited = ({String url, WifiLock? lock, bool remove});

/// An address's sheet: change it, test it, lock it to a Wi-Fi, or remove
/// it. [i] null adds one.
Future<void> _edit(BuildContext context, WidgetRef ref, int? i) async {
  final addresses = ref.read(settingsProvider).addresses;
  if (i != null && i >= addresses.length) return;
  final at = i == null ? null : addresses[i];
  final text = TextEditingController(text: at?.url ?? '');
  final done = await showPhloxSheet<_Edited>(
    context,
    title: at == null ? 'add an address' : shortAddress(at.url),
    builder: (context) => AddressEditor(controller: text, lock: at?.lock, canRemove: at != null && addresses.length > 1),
  );
  disposeAfterSheet(text);
  if (done == null) return;
  if (done.remove) {
    if (i != null) _setAddresses(ref, (l) => i < l.length && l.length > 1 ? (l..removeAt(i)) : l);
    return;
  }
  final url = done.url;
  if (url.isEmpty) return;
  if (addresses.indexed.any((e) => e.$2.url == url && e.$1 != i)) {
    if (context.mounted) showNote(context, '${shortAddress(url)} is in the list already');
    return;
  }
  final saved = ServerAddress(url, lock: done.lock);
  _setAddresses(ref, (l) => i == null ? (l..add(saved)) : (i < l.length ? (l..[i] = saved) : l));
}

/// An address field with a test button, the Wi-Fi lock, and remove.
class AddressEditor extends ConsumerStatefulWidget {
  const AddressEditor({super.key, required this.controller, this.lock, this.canRemove = false});

  final TextEditingController controller;
  final WifiLock? lock;
  final bool canRemove;

  @override
  ConsumerState<AddressEditor> createState() => _AddressEditorState();
}

class _AddressEditorState extends ConsumerState<AddressEditor> {
  String? _result;
  var _ok = false;
  var _busy = false;
  late WifiLock? _lock = widget.lock;

  /// The Wi-Fi the phone is on, when Android says (read without asking).
  String? _here;
  String? _lockNote;
  var _locking = false;

  @override
  void initState() {
    super.initState();
    ref.read(netGuardProvider).wifi.now().then((n) {
      if (mounted) setState(() => _here = n?.name);
    });
  }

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

  /// Locks to the Wi-Fi the phone is on now (asking for location if
  /// needed), or unlocks.
  Future<void> _setLock(bool on) async {
    if (!on) {
      setState(() {
        _lock = null;
        _lockNote = null;
      });
      return;
    }
    if (_locking) return;
    setState(() => _locking = true);
    final now = await _fixLocation(context, ref);
    if (!mounted) return;
    final name = now?.name;
    setState(() {
      _locking = false;
      _here = name ?? _here;
      if (name != null) _lock = WifiLock(name: name);
      _lockNote = name != null
          ? null
          : switch (now?.why) {
              null => 'connect to the wi-fi first',
              WifiHidden.permission => 'phlox needs location only to read the wi-fi name',
              WifiHidden.precise => 'phlox needs precise location to read the wi-fi name',
              WifiHidden.off => 'turn on location, then try again',
              WifiHidden.hidden => "android didn't say which wi-fi. try again",
            };
    });
  }

  void _save() => Navigator.of(context).pop<_Edited>((url: normalizeAddress(widget.controller.text), lock: _lock, remove: false));

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final lock = _lock;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        LineField(
          controller: widget.controller,
          mono: true,
          autofocus: widget.lock == null && widget.controller.text.isEmpty,
          keyboardType: TextInputType.url,
          hint: '192.168.1.20:2283',
          onSubmitted: (_) => _test(),
        ),
        const SizedBox(height: 6),
        Text('a number on your network, an address through your vpn, or https', style: PhloxText.mono(11, color: c.muted)),
        if (_result != null) ...[
          const SizedBox(height: 12),
          StatusLine(text: _result!, ok: _ok),
        ],
        const SizedBox(height: 14),
        SettingRow(
          title: 'only on this wi-fi',
          subtitle: lock == null ? 'other networks never get it, even with the same numbers' : 'only on ${lock.name}',
          trailing: PhloxSwitch(label: 'only on this wi-fi', value: lock != null, onChanged: _setLock),
          divider: lock != null && _here != null && _here != lock.name,
        ),
        if (lock != null && _here != null && _here != lock.name)
          SettingRow(
            title: 'on $_here now',
            divider: false,
            trailing: _SmallAction(text: 'use $_here instead', onTap: () => _setLock(true)),
          ),
        if (_lockNote != null) ...[
          const SizedBox(height: 6),
          StatusLine(text: _lockNote!, ok: false),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(child: OutlineButton(label: 'test', busy: _busy, onTap: _test)),
            const SizedBox(width: 10),
            Expanded(child: PrimaryButton(label: 'save', onTap: _save)),
          ],
        ),
        if (widget.canRemove) ...[
          const SizedBox(height: 6),
          Center(
            child: _SmallAction(
              text: 'remove this address',
              color: c.danger,
              onTap: () => Navigator.of(context).pop<_Edited>((url: '', lock: null, remove: true)),
            ),
          ),
        ],
      ],
    );
  }
}
