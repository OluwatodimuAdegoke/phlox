import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import 'models.dart';
import 'providers.dart';
import 'settings/settings.dart';

enum Place { home, away }

/// Which address Phlox is using right now.
class Connection {
  const Connection({this.place, this.address, this.check, this.looking = false, this.sessionEnded = false, this.signIns = 0});

  /// Null when neither address answers (or before the first look).
  final Place? place;
  final String? address;
  final ServerCheck? check;

  /// Trying the addresses right now.
  final bool looking;

  /// The server said the login session ended: sign in again.
  final bool sessionEnded;

  /// Goes up on every sign-in, so backup can carry on straight away.
  final int signIns;

  bool get connected => place != null;

  Connection copyWith({bool? looking, bool? sessionEnded, int? signIns}) =>
      Connection(place: place, address: address, check: check, looking: looking ?? this.looking, sessionEnded: sessionEnded ?? this.sessionEnded, signIns: signIns ?? this.signIns);
}

/// Something to listen to for network changes (wi-fi on or off, a new
/// network). Nothing in tests; main.dart gives it the phone's.
final networkChangesProvider = Provider<Stream<void>>((ref) => const Stream.empty());

/// Finds the server: both addresses are tried at once, home wins when it
/// answers (straight across the wi-fi), else the away address (Tailscale).
/// Looks again when the network changes or an address is edited.
class ConnectionNotifier extends Notifier<Connection> {
  var _run = 0;
  Future<Connection>? _looking;

  @override
  Connection build() {
    ref.listen(settingsProvider.select((s) => (s.homeAddress, s.awayAddress, s.setupDone)), (_, _) => look());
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
  Future<Connection> look() => _looking ??= _look().whenComplete(() => _looking = null);

  Future<Connection> _look() async {
    final run = ++_run;
    state = state.copyWith(looking: true);
    final s = ref.read(settingsProvider);
    final server = ref.read(serverSourceProvider);
    Future<ServerCheck> tryOne(String a) => a.trim().isEmpty ? Future.value(const ServerCheck(ok: false, error: 'not set')) : server.check(a);
    final checks = await Future.wait([tryOne(s.homeAddress), tryOne(s.awayAddress)]);
    final (place, address, check) = checks[0].ok
        ? (Place.home, s.homeAddress, checks[0])
        : checks[1].ok
            ? (Place.away, s.awayAddress, checks[1])
            : (null, null, null);
    var ended = state.sessionEnded;
    if (address != null && s.setupDone && !ended) {
      ended = await server.stillSignedIn(address) == false;
    }
    if (run != _run || !ref.mounted) return state;
    return state = Connection(place: place, address: address, check: check, sessionEnded: ended, signIns: state.signIns);
  }

  /// The address that works now: the one in use, or a fresh look.
  Future<String?> address() async => state.connected ? state.address : (await look()).address;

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
