import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/phlox_colors.dart';
import '../../core/theme/phlox_theme.dart';
import '../../core/widgets/phlox_widgets.dart';
import '../../data/models.dart';
import '../../data/connection.dart';
import '../../data/providers.dart';
import '../../data/settings/settings.dart';
import '../backup/backup_screen.dart';
import '../../core/widgets/pressable.dart';

/// First-time setup: four steps shown as knots on a thread
/// (server, sign in, permissions, folders).
class SetupFlow extends ConsumerStatefulWidget {
  const SetupFlow({super.key, this.startAt = 0, this.signInOnly = false});

  /// For previews and tests.
  final int startAt;

  /// Just the sign-in step, for when the server ended the session.
  final bool signInOnly;

  /// Signing in again after the session ended.
  const SetupFlow.signInAgain({super.key})
      : startAt = 1,
        signInOnly = true;

  @override
  ConsumerState<SetupFlow> createState() => _SetupFlowState();
}

class _SetupFlowState extends ConsumerState<SetupFlow> {
  static const steps = ['server', 'sign in', 'permissions', 'folders'];

  late int _step = widget.startAt;

  /// Signing in again, but went back to change the addresses first.
  var _fixing = false;

  bool get _justSignIn => widget.signInOnly && !_fixing;
  /// One field per address, in the order they're tried.
  late final List<TextEditingController> _addresses;
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void initState() {
    super.initState();
    final s = ref.read(settingsProvider);
    _addresses = [for (final a in s.addresses) TextEditingController(text: a.url)];
    if (_addresses.isEmpty) _addresses.add(TextEditingController());
  }

  @override
  void dispose() {
    for (final t in [..._addresses, _email, _password]) {
      t.dispose();
    }
    super.dispose();
  }

  void _next() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_step == 0) {
      // Locks set in settings stay with their address.
      final before = {for (final a in ref.read(settingsProvider).addresses) a.url: a};
      final urls = [for (final t in _addresses) normalizeAddress(t.text)].where((u) => u.isNotEmpty).toSet();
      ref.read(settingsProvider.notifier).update((s) => s.copyWith(addresses: [for (final u in urls) before[u] ?? ServerAddress(u)]));
    }
    if (widget.signInOnly && _step == 1) return; // the app shell comes back by itself
    if (_step < steps.length - 1) {
      setState(() => _step++);
    } else {
      ref.read(settingsProvider.notifier).update((s) => s.copyWith(setupDone: true));
    }
  }

  void _back() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _step--);
  }

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return PopScope(
      canPop: _step == 0 || _justSignIn,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
        child: Scaffold(
          backgroundColor: c.background,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 44,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _step == 0 || _justSignIn
                          ? null
                          : Semantics(
                              button: true,
                              label: 'back',
                              excludeSemantics: true,
                              child: Pressable(
                                behavior: HitTestBehavior.opaque,
                                onTap: _back,
                                child: const SizedBox(width: 44, height: 44, child: Align(alignment: Alignment.centerLeft, child: PhloxIcon(PhloxIconKind.back))),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _StepThread(steps: steps, current: _step),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: KeyedSubtree(
                        key: ValueKey(_step),
                        child: switch (_step) {
                          0 => _ServerStep(addresses: _addresses, onAdd: () => setState(() => _addresses.add(TextEditingController())), onNext: _next),
                          1 => _SignInStep(
                              email: _email,
                              password: _password,
                              onNext: _next,
                              note: widget.signInOnly ? "Phlox isn't signed in to your server (never signed in, signed out there, or the login expired). Sign in to keep backing up." : null,
                              onChangeAddresses: widget.signInOnly
                                  ? () => setState(() {
                                        _fixing = true;
                                        _step = 0;
                                      })
                                  : null,
                            ),
                          2 => _PermissionsStep(onNext: _next),
                          _ => _FoldersStep(onNext: _next),
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The four knots: done and current ones filled orange, later ones hollow.
class _StepThread extends StatelessWidget {
  const _StepThread({required this.steps, required this.current});

  final List<String> steps;
  final int current;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return Semantics(
      label: 'step ${current + 1} of ${steps.length}, ${steps[current]}',
      excludeSemantics: true,
      child: SizedBox(
        height: 44,
        child: Stack(
          children: [
            Positioned(left: 6, right: 6, top: 6, child: SizedBox(height: 1, child: ColoredBox(color: c.thread))),
            Positioned(
              left: 6,
              right: 6,
              top: 6,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: current / (steps.length - 1),
                child: SizedBox(height: 1, child: ColoredBox(color: c.accent)),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < steps.length; i++)
                  Column(
                    crossAxisAlignment: i == 0
                        ? CrossAxisAlignment.start
                        : i == steps.length - 1
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 13,
                        height: 13,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i <= current ? c.accent : c.background,
                          border: i <= current ? null : Border.all(color: c.dotLater, width: 1.5),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(steps[i], style: PhloxText.mono(11, color: i == current ? c.ink : c.muted)),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared layout of a step: number, big title, text, fields, and the
/// continue button pinned to the bottom.
class _StepPage extends StatelessWidget {
  const _StepPage({required this.number, required this.title, required this.body, required this.children, required this.button});

  final int number;
  final String title;
  final String body;
  final List<Widget> children;
  final Widget button;

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              const SizedBox(height: 28),
              Text('step $number of 4', style: PhloxText.mono(11, color: c.muted)),
              const SizedBox(height: 8),
              Semantics(
                header: true,
                child: Text(title, style: PhloxText.sans(34, weight: FontWeight.w500, color: c.ink, letterSpacing: -0.68).copyWith(height: 1.15)),
              ),
              const SizedBox(height: 12),
              Text(body, style: PhloxText.sans(15, color: dark(context) ? c.muted : PhloxColors.paperText).copyWith(height: 1.5)),
              ...children,
              const SizedBox(height: 20),
            ],
          ),
        ),
        button,
      ],
    );
  }

  static bool dark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Text(text, style: PhloxText.sans(15, weight: FontWeight.w500, color: PhloxColors.of(context).ink)),
      );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(text, style: PhloxText.mono(11, color: PhloxColors.of(context).muted)),
      );
}

class _ServerStep extends ConsumerStatefulWidget {
  const _ServerStep({required this.addresses, required this.onAdd, required this.onNext});

  final List<TextEditingController> addresses;
  final VoidCallback onAdd;
  final VoidCallback onNext;

  @override
  ConsumerState<_ServerStep> createState() => _ServerStepState();
}

class _ServerStepState extends ConsumerState<_ServerStep> {
  final _listening = <TextEditingController>{};

  void _listen() {
    for (final t in widget.addresses) {
      if (_listening.add(t)) t.addListener(_typed);
    }
  }

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(_ServerStep old) {
    super.didUpdateWidget(old);
    _listen();
  }

  @override
  void dispose() {
    for (final t in _listening) {
      t.removeListener(_typed);
    }
    super.dispose();
  }

  List<String> get _texts => [for (final t in widget.addresses) t.text];
  List<String> _tested = const [];
  List<ServerCheck?> _checks = const [];
  var _busy = false;

  /// A changed address makes an old test result stale. (Moving the cursor
  /// also notifies, so compare the text.)
  void _typed() {
    if (_checks.isEmpty || _sameAsTested) return;
    setState(() => _checks = const []);
  }

  bool get _sameAsTested => _tested.length == _texts.length && [for (var i = 0; i < _tested.length; i++) _tested[i] == _texts[i]].every((x) => x);

  Future<void> _test() async {
    if (_busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    // The old answers go, so new ones are seen to arrive even if the same.
    setState(() {
      _busy = true;
      _checks = const [];
    });
    final server = ref.read(serverSourceProvider);
    final tested = _texts;
    final checks = await Future.wait([for (final t in tested) t.trim().isEmpty ? Future.value(null) : server.check(t)]);
    if (!mounted) return;
    setState(() {
      _tested = tested;
      _busy = false;
      _checks = checks;
    });
  }

  bool get _reachable => _checks.any((c) => c?.ok ?? false);

  @override
  Widget build(BuildContext context) {
    // At least one address must answer before going on; continue runs the
    // test itself if it hasn't been run.
    final typed = _texts.any((t) => t.trim().isNotEmpty);
    return _StepPage(
      number: 1,
      title: 'connect to your server',
      body: 'Your photos stay on your server. Add its address, and more if you reach it different ways (at home, through a vpn): the first one that works is used.',
      button: PrimaryButton(
        label: 'continue',
        busy: _busy,
        onTap: _reachable
            ? widget.onNext
            : typed
                ? () async {
                    await _test();
                    if (mounted && _reachable) widget.onNext();
                  }
                : null,
      ),
      children: [
        for (var i = 0; i < widget.addresses.length; i++) ...[
          _FieldLabel(i == 0 ? 'address' : 'address ${i + 1}'),
          LineField(controller: widget.addresses[i], mono: true, keyboardType: TextInputType.url, hint: i == 0 ? '192.168.1.20:2283' : '100.64.0.1:2283', label: 'address ${i + 1}', onSubmitted: (_) => _test()),
          if (i < _checks.length && _checks[i] != null) ...[
            const SizedBox(height: 8),
            StatusLine(text: _checks[i]!.ok ? 'immich ${_checks[i]!.version} · ${_checks[i]!.millis} ms' : _checks[i]!.error ?? "can't reach it", ok: _checks[i]!.ok),
          ],
        ],
        const _Hint("a number on your network, an address through your vpn, or https · names like photos.local don't work on android"),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlineButton(label: 'test', expand: false, busy: _busy, onTap: _test),
            OutlineButton(label: '+ another address', expand: false, onTap: widget.onAdd),
          ],
        ),
      ],
    );
  }
}

class _SignInStep extends ConsumerStatefulWidget {
  const _SignInStep({required this.email, required this.password, required this.onNext, this.note, this.onChangeAddresses});

  /// A way back to the addresses (when signing in again).
  final VoidCallback? onChangeAddresses;

  /// Shown instead of the usual text (when a session ended).
  final String? note;

  final TextEditingController email;
  final TextEditingController password;
  final VoidCallback onNext;

  @override
  ConsumerState<_SignInStep> createState() => _SignInStepState();
}

class _SignInStepState extends ConsumerState<_SignInStep> {
  String? _error;
  var _busy = false;

  Future<void> _signIn() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _busy = true);
    // Sign in wherever the server answers: home or Tailscale.
    final connection = ref.read(connectionProvider.notifier);
    final address = (await connection.look()).address;
    if (!mounted) return;
    final s = ref.read(settingsProvider);
    final error = address == null
        ? "can't reach your server at ${s.addresses.map((a) => shortAddress(a.url)).join(' or ')}"
        : await ref.read(serverSourceProvider).signIn(address, widget.email.text.trim(), widget.password.text);
    if (!mounted) return;
    if (error == null) {
      // The password is only needed once.
      widget.password.clear();
      await switchAccount(ref.read);
      if (!mounted) return;
      connection.signedIn();
      ref.invalidate(signedInAsProvider);
    }
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) widget.onNext();
  }

  @override
  Widget build(BuildContext context) {
    return _StepPage(
      number: 2,
      title: 'sign in to immich',
      body: widget.note ?? 'Use your Immich account. Phlox keeps a login session on this phone, never your password.',
      button: PrimaryButton(label: 'sign in', busy: _busy, onTap: _signIn),
      children: [
        const _FieldLabel('email'),
        LineField(controller: widget.email, keyboardType: TextInputType.emailAddress, hint: 'you@example.com', label: 'email'),
        const _FieldLabel('password'),
        PasswordField(controller: widget.password, onSubmitted: (_) => _signIn()),
        if (_error != null) ...[
          const SizedBox(height: 12),
          StatusLine(text: _error!, ok: false),
        ],
        if (widget.onChangeAddresses != null) ...[
          const SizedBox(height: 18),
          Align(alignment: Alignment.centerLeft, child: OutlineButton(label: 'change server addresses', expand: false, onTap: widget.onChangeAddresses)),
        ],
      ],
    );
  }
}

class _PermissionsStep extends ConsumerStatefulWidget {
  const _PermissionsStep({required this.onNext});

  final VoidCallback onNext;

  @override
  ConsumerState<_PermissionsStep> createState() => _PermissionsStepState();
}

class _PermissionsStepState extends ConsumerState<_PermissionsStep> with WidgetsBindingObserver {
  var _photos = MediaAccess.no;
  var _notifications = false;
  var _background = false;
  // Media management: null on phones without it (before Android 12).
  bool? _manage;

  /// Asked once and still no: Android won't ask again, only its settings help.
  var _photosRefused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _read();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back from Android's settings: see what changed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _read();
  }

  Future<void> _read() async {
    final m = ref.read(phoneMediaProvider);
    final (photos, notifications, background, manage) = (await m.photoAccess(), await m.notificationsAllowed(), await m.backgroundAllowed(), await m.trashWithoutAsking());
    if (!mounted) return;
    setState(() {
      _photos = photos;
      _notifications = notifications;
      _background = background;
      _manage = manage;
    });
    ref.invalidate(phoneFoldersProvider);
  }

  Future<void> _askPhotos() async {
    final m = ref.read(phoneMediaProvider);
    if (_photosRefused) return m.openAppSettings();
    final got = await m.askPhotos();
    if (!mounted) return;
    setState(() {
      _photos = got;
      _photosRefused = got == MediaAccess.no;
    });
    ref.invalidate(phoneFoldersProvider);
  }

  Future<void> _ask(Future<bool> Function() ask, void Function(bool) set) async {
    final got = await ask();
    if (mounted) setState(() => set(got));
  }

  @override
  Widget build(BuildContext context) {
    final c = PhloxColors.of(context);
    final m = ref.read(phoneMediaProvider);
    final rows = [
      (
        'photos and videos',
        switch (_photos) {
          MediaAccess.all => 'needed to back them up',
          MediaAccess.some => 'only the photos you picked · tap to allow all',
          MediaAccess.no => _photosRefused ? 'turned off · allow it in android settings' : 'needed to back them up',
        },
        _photos == MediaAccess.all,
        _photos == MediaAccess.no && _photosRefused ? 'settings' : 'allow',
        _askPhotos,
      ),
      ('notifications', 'shows backup progress', _notifications, 'allow', () => _ask(m.askNotifications, (v) => _notifications = v)),
      ('run in the background', "so Android doesn't stop a backup halfway", _background, 'allow', () => _ask(m.askBackground, (v) => _background = v)),
      // Android's own page; read again on return.
      if (_manage != null) ('manage media', 'trash without asking', _manage!, 'allow', () => m.openTrashWithoutAsking()),
    ];
    return _StepPage(
      number: 3,
      title: 'let phlox back up',
      body: 'Android asks for each of these. Only photos and videos is required.',
      button: PrimaryButton(label: 'continue', onTap: _photos != MediaAccess.no ? widget.onNext : null),
      children: [
        const SizedBox(height: 18),
        Stack(
          children: [
            Positioned(left: 5, top: 0, bottom: 0, child: SizedBox(width: 1, child: ColoredBox(color: c.thread))),
            Column(
              children: [
                for (final (name, why, allowed, action, onTap) in rows)
                  Row(
                    children: [
                      SizedBox(width: 26, child: Align(alignment: Alignment.centerLeft, child: Knot(size: 11, color: allowed ? c.accent : c.dotLater))),
                      Expanded(
                        child: DecoratedBox(
                          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 62),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(name, style: PhloxText.sans(15, color: c.ink)),
                                      const SizedBox(height: 2),
                                      Text(why, style: PhloxText.mono(11, color: c.muted)),
                                    ],
                                  ),
                                ),
                                allowed
                                    ? Text('allowed', style: PhloxText.mono(12, color: c.accent))
                                    : Semantics(
                                        button: true,
                                        label: '$action $name',
                                        excludeSemantics: true,
                                        child: Pressable(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: onTap,
                                          child: SizedBox(
                                            height: 44,
                                            child: Padding(
                                              padding: const EdgeInsets.only(left: 12),
                                              child: Center(child: Text(action, style: PhloxText.mono(12, color: c.ink))),
                                            ),
                                          ),
                                        ),
                                      ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _FoldersStep extends ConsumerWidget {
  const _FoldersStep({required this.onNext});

  final VoidCallback onNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    void set(AppSettings Function(AppSettings s) change) => ref.read(settingsProvider.notifier).update(change);
    return _StepPage(
      number: 4,
      title: 'pick folders to back up',
      body: 'New photos in these folders upload on their own. You can change this later in backup.',
      button: PrimaryButton(label: 'start backup', onTap: onNext),
      children: [
        const SizedBox(height: 14),
        const FolderSwitches(),
        const SizedBox(height: 10),
        SettingRow(
          title: 'photos already on the phone',
          trailing: PhloxSwitch(label: 'back up photos already on the phone', value: s.backupExisting, onChanged: (on) => set((s) => s.copyWith(backupExisting: on))),
        ),
        const _Hint('off: only photos taken from now on'),
      ],
    );
  }
}
