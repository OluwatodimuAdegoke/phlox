import 'dart:async';

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import 'immich/net_rules.dart';
import 'models.dart';
import 'providers.dart';
import 'settings/settings.dart';

/// Which address Phlox is using right now.
class Connection {
  const Connection({this.address, this.check, this.looking = false, this.sessionEnded = false, this.signIns = 0});

  /// The address in use; null when none answers (or before the first look).
  final String? address;
  final ServerCheck? check;

  /// Trying the addresses right now.
  final bool looking;

  /// The server said the login session ended: sign in again.
  final bool sessionEnded;

  /// Goes up on every sign-in, so backup can carry on straight away.
  final int signIns;

  bool get connected => address != null;

  Connection copyWith({bool? looking, bool? sessionEnded, int? signIns}) =>
      Connection(address: address, check: check, looking: looking ?? this.looking, sessionEnded: sessionEnded ?? this.sessionEnded, signIns: signIns ?? this.signIns);
}

/// The rules every connection to the server follows (main.dart gives it
/// the phone's Wi-Fi; tests none).
final netGuardProvider = Provider<NetGuard>((ref) => NetGuard(addresses: () => ref.read(settingsProvider).addresses));

/// Something to listen to for network changes (wi-fi on or off, a new
/// network). Nothing in tests; main.dart gives it the phone's.
final networkChangesProvider = Provider<Stream<void>>((ref) => const Stream.empty());

/// Finds the server: every address is tried at once (each only where its
/// rules allow: see NetGuard), and the first in the list that answers is
/// used. Looks again when the network changes or an address is edited.
class ConnectionNotifier extends Notifier<Connection> {
  var _run = 0;
  Future<Connection>? _looking;

  @override
  Connection build() {
    // Addresses changed during a look: one more after it, with the new ones.
    ref.listen(settingsProvider.select((s) => (jsonEncode([for (final a in s.addresses) a.toJson()]), s.setupDone)), (_, _) {
      if (_looking != null) {
        _again = true;
      } else {
        look();
      }
    });
    // Android tells of a new network before it has switched over, so a look
    // right then can miss the home address: look again once it has settled.
    Timer? settle;
    final sub = ref.watch(networkChangesProvider).listen((_) {
      look();
      settle?.cancel();
      settle = Timer(const Duration(seconds: 5), look);
    });
    ref.onDispose(() {
      settle?.cancel();
      sub.cancel();
    });
    if (ref.read(settingsProvider).setupDone) Future.microtask(look);
    return const Connection(looking: true);
  }

  /// Tries the addresses now. Calls made while a look is running share it.
  Future<Connection> look() {
    final going = _looking;
    if (going != null) return going;
    return _looking = _lookUntilSettled().whenComplete(() => _looking = null);
  }

  var _again = false;

  Future<Connection> _lookUntilSettled() async {
    Connection c;
    do {
      _again = false;
      c = await _look();
    } while (_again && ref.mounted);
    return c;
  }

  Future<Connection> _look() async {
    final run = ++_run;
    state = state.copyWith(looking: true);
    final s = ref.read(settingsProvider);
    final server = ref.read(serverSourceProvider);
    // The first address in the list that answers, as soon as every one
    // before it has failed: a slow address later in the list (one that
    // takes seconds to give up) doesn't hold up one that answered.
    final n = s.addresses.length;
    final results = List<ServerCheck?>.filled(n, null);
    final decided = Completer<int>();
    void decide() {
      if (decided.isCompleted) return;
      for (var i = 0; i < n; i++) {
        final r = results[i];
        if (r == null) return;
        if (r.ok) return decided.complete(i);
      }
      decided.complete(-1);
    }

    if (n == 0) decided.complete(-1);
    for (var i = 0; i < n; i++) {
      unawaited(server.check(s.addresses[i].url).then((c) => c, onError: (Object _) => const ServerCheck(ok: false, error: 'no answer')).then((c) {
        results[i] = c;
        decide();
      }));
    }
    final first = await decided.future;
    final (address, check) = first < 0 ? (null, null) : (s.addresses[first].url, results[first]);
    var ended = state.sessionEnded;
    if (address != null && s.setupDone && !ended) {
      ended = await server.stillSignedIn(address) == false;
    }
    if (run != _run || !ref.mounted) return state;
    _missedAt = address == null ? DateTime.now() : null;
    return state = Connection(address: address, check: check, sessionEnded: ended, signIns: state.signIns);
  }

  /// When the last look found no address.
  DateTime? _missedAt;

  /// After a look finds nothing, asking for the address gives nothing for
  /// this long instead of looking again: a page of pictures from an
  /// unreachable Pi would otherwise look once per picture. A network
  /// change or an edited address still looks at once.
  static const missedFor = Duration(seconds: 10);

  /// The address that works now: the one in use, or a fresh look.
  Future<String?> address() async {
    if (state.connected) return state.address;
    final missed = _missedAt;
    if (_looking == null && missed != null && DateTime.now().difference(missed) < missedFor) return null;
    return (await look()).address;
  }

  /// After signing in again.
  void signedIn() => state = state.copyWith(sessionEnded: false, signIns: state.signIns + 1);

  /// After signing out: nothing to check until setup is done again.
  void signedOut() => state = const Connection();
}

final connectionProvider = NotifierProvider<ConnectionNotifier, Connection>(ConnectionNotifier.new);

/// After signing in: when it's a different account (or server) from the
/// one the phone's records are about, they're forgotten first, so another
/// account's photos never show as yours and every photo is checked again.
Future<void> switchAccount(Reader read) async {
  final now = await read(serverSourceProvider).account ?? '';
  // Saved by an earlier version as "<server>|<id>": the same account.
  final before = read(settingsProvider).account.split('|').last;
  if (now == before) {
    if (read(settingsProvider).account != now) read(settingsProvider.notifier).update((s) => s.copyWith(account: now));
    return;
  }
  if (before.isNotEmpty) await read(forgetAccountProvider)();
  read(settingsProvider.notifier).update((s) => s.copyWith(account: now));
}

/// `ref.read` (or a container's), to pass along.
typedef Reader = T Function<T>(ProviderListenable<T> provider);
