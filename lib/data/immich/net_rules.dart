import 'dart:async';
import 'dart:io' hide BytesBuilder;
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../models.dart' show normalizeAddress;
import '../repositories.dart' show NotAllowed;
import '../settings/settings.dart' show ServerAddress, WifiLock;

/// The Wi-Fi network the phone is on: its name, null when Android won't
/// say, and then [why] (see WifiNow.kt).
typedef WifiNetwork = ({String? name, WifiHidden? why});

/// Why Android won't say the Wi-Fi's name.
enum WifiHidden {
  /// Location isn't allowed.
  permission,

  /// Only approximate location is allowed.
  precise,

  /// Location is turned off.
  off,

  /// In the background, on a connection Phlox hasn't seen while open.
  hidden,
}

/// Reads the Wi-Fi network now; null when not on Wi-Fi.
abstract interface class WifiReader {
  Future<WifiNetwork?> now();
}

/// The phone's Wi-Fi, from Android (WifiNow.kt).
class AndroidWifi implements WifiReader {
  const AndroidWifi();
  static const _channel = MethodChannel('phlox/wifi');

  @override
  Future<WifiNetwork?> now() async {
    try {
      final m = await _channel.invokeMapMethod<String, String?>('now');
      if (m == null) return null;
      final name = m['name'];
      if (name != null && name.isNotEmpty) return (name: name, why: null);
      return (name: null, why: WifiHidden.values.where((w) => w.name == m['why']).firstOrNull ?? WifiHidden.hidden);
    } on Object {
      // Can't tell: not the same as "not on Wi-Fi".
      return (name: null, why: WifiHidden.hidden);
    }
  }

  /// Opens Android's location settings.
  static Future<void> openLocationSettings() async {
    try {
      await _channel.invokeMethod<void>('locationSettings');
    } on Object {
      // Nothing to open.
    }
  }
}

/// A Wi-Fi that can't be read (tests).
class NoWifi implements WifiReader {
  const NoWifi();
  @override
  Future<WifiNetwork?> now() async => (name: null, why: WifiHidden.hidden);
}

/// What kind of network a link is on.
enum LinkKind { wifi, ethernet, vpn, mobile, other }

/// A range of addresses: an address and how many leading bits are fixed
/// (192.168.1.0/24).
typedef Subnet = ({InternetAddress address, int prefix});

/// One of the phone's network links: its interface (wlan0, tun0, rmnet…),
/// its kind, its addresses with their network's real size, and, for a
/// VPN, the ranges it routes.
typedef Link = ({String name, LinkKind kind, List<Subnet> addresses, List<Subnet> routes});

/// The phone's links, from Android (WifiNow.kt), which knows each
/// network's kind and size; else guessed from the interfaces.
Future<List<Link>> androidLinks() async {
  try {
    final list = await const MethodChannel('phlox/wifi').invokeListMethod<Map<Object?, Object?>>('links');
    if (list != null) return [for (final m in list) ?_linkFrom(m)];
  } on Object {
    // Guessed below.
  }
  return phoneLinks();
}

Link? _linkFrom(Map<Object?, Object?> m) {
  List<Subnet> subnets(Object? v) => [
        if (v is List)
          for (final x in v)
            if (x is List && x.length == 2 && x[0] is String && x[1] is int && InternetAddress.tryParse(x[0] as String) != null) (address: InternetAddress(x[0] as String), prefix: x[1] as int),
      ];
  final kind = LinkKind.values.where((k) => k.name == m['kind']).firstOrNull;
  if (kind == null) return null;
  return (name: m['name'] is String ? m['name'] as String : '', kind: kind, addresses: subnets(m['addresses']), routes: subnets(m['routes']));
}

/// The phone's links guessed from its interfaces (off Android, or if
/// Android won't say): the kind from the name, a home network's usual
/// size (/24, or /64 for IPv6), and no VPN routes.
Future<List<Link>> phoneLinks() async => [
      for (final i in await NetworkInterface.list(includeLinkLocal: true, type: InternetAddressType.any))
        (
          name: i.name,
          kind: kindOf(i.name),
          addresses: [for (final a in i.addresses) (address: a, prefix: a.type == InternetAddressType.IPv4 ? 24 : 64)],
          routes: const <Subnet>[],
        ),
    ];

/// A link's kind from its interface's name.
LinkKind kindOf(String name) {
  final n = name.toLowerCase();
  if (RegExp(r'^(tun|wg|ppp|ipsec|utun|tailscale)').hasMatch(n)) return LinkKind.vpn;
  if (n.startsWith('wlan')) return LinkKind.wifi;
  if (RegExp(r'^(eth|en)').hasMatch(n)) return LinkKind.ethernet;
  if (RegExp(r'^(rmnet|ccmni|clat|v4-|pdp|seth|wwan|rev_rmnet)').hasMatch(n)) return LinkKind.mobile;
  return LinkKind.other;
}

/// Where a locked address stands right now.
enum WifiLockState {
  /// On its Wi-Fi.
  here,

  /// On another network, or none.
  elsewhere,

  /// Android won't say which Wi-Fi: location isn't allowed.
  noPermission,

  /// Only approximate location is allowed.
  notPrecise,

  /// Location is turned off.
  locationOff,

  /// Android won't say in the background (Phlox hasn't been open on this
  /// connection).
  unknown,
}

/// What to show for a lock that keeps its address from being used.
String lockProblem(WifiLock lock, WifiLockState state) => switch (state) {
      WifiLockState.here => '',
      WifiLockState.elsewhere => 'only used on ${lock.name}',
      WifiLockState.noPermission => 'allow location so phlox can check the wi-fi',
      WifiLockState.notPrecise => 'allow precise location so phlox can check the wi-fi',
      WifiLockState.locationOff => 'turn on location so phlox can check the wi-fi',
      WifiLockState.unknown => "can't check the wi-fi until phlox is opened",
    };

/// The rules for every connection Phlox makes to the server and the helper:
///
/// - An address locked to a Wi-Fi is used only on a Wi-Fi with that name,
///   so another network using the same numbers never gets anything. (The
///   phone joins a saved Wi-Fi by itself only with its password, so a
///   copy of the name alone isn't enough.)
/// - Plain http only goes to a private address on a network the phone is on
///   right now: one of its own links has an address next to it (the same
///   home network, or a VPN that gives the phone an address on the server's
///   network). Through a VPN that doesn't lead there (a commercial one), or
///   over mobile data, the request would land in someone else's network,
///   so it isn't sent.
/// - Anything else needs https.
///
/// [client] enforces them where it connects: the address checked is the one
/// connected to (a name is looked up once), for every request it makes.
class NetGuard {
  NetGuard({required this.addresses, this.wifi = const NoWifi(), Future<List<InternetAddress>> Function(String host)? lookup, Future<List<Link>> Function()? links})
      : _lookup = lookup ?? InternetAddress.lookup,
        _links = links ?? phoneLinks;

  /// The server's addresses, from settings (read each time).
  final List<ServerAddress> Function() addresses;
  final WifiReader wifi;
  final Future<List<InternetAddress>> Function(String host) _lookup;
  final Future<List<Link>> Function() _links;

  /// The lock of the address with [uri]'s host, if it has one (the helper is
  /// on the same host, so it follows the same lock).
  WifiLock? lockFor(Uri uri) {
    final host = uri.host.toLowerCase();
    for (final a in addresses()) {
      final at = Uri.tryParse(normalizeAddress(a.url));
      if (at != null && at.host.toLowerCase() == host && a.lock != null) return a.lock;
    }
    return null;
  }

  Future<WifiLockState> lockState(WifiLock lock) async {
    final now = await wifi.now();
    if (now == null) return WifiLockState.elsewhere;
    if (now.name == null) {
      return switch (now.why) {
        WifiHidden.permission => WifiLockState.noPermission,
        WifiHidden.precise => WifiLockState.notPrecise,
        WifiHidden.off => WifiLockState.locationOff,
        _ => WifiLockState.unknown,
      };
    }
    return now.name == lock.name ? WifiLockState.here : WifiLockState.elsewhere;
  }

  /// Whether [uri] may be used now: an error to show, or null.
  Future<String?> check(Uri uri) async => (await _resolve(uri)).$2;

  /// The addresses to connect to for [uri], or the reason not to.
  Future<(List<InternetAddress>, String?)> _resolve(Uri uri) async {
    final lock = lockFor(uri);
    if (lock != null) {
      final state = await lockState(lock);
      if (state != WifiLockState.here) return (const <InternetAddress>[], lockProblem(lock, state));
    }
    if (uri.scheme == 'https') return (const <InternetAddress>[], null);
    if (uri.scheme != 'http') return (const <InternetAddress>[], 'addresses start with http:// or https://');
    final host = uri.host;
    if (host.isEmpty) return (const <InternetAddress>[], 'add an address, like 192.168.1.20:2283');
    final List<InternetAddress> found;
    final literal = InternetAddress.tryParse(host);
    if (literal != null) {
      found = [literal];
    } else {
      try {
        found = await _lookup(host).timeout(const Duration(seconds: 3));
      } on Object {
        return (const <InternetAddress>[], "can't find $host");
      }
      if (found.isEmpty) return (const <InternetAddress>[], "can't find $host");
    }
    if (!found.every(isPrivate)) return (const <InternetAddress>[], _public);
    if (found.every((a) => a.isLoopback)) return (found, null);
    final links = await _links();
    final reachable = [for (final a in found) if (links.any((l) => reaches(a, l))) a];
    if (reachable.isEmpty) return (const <InternetAddress>[], 'not on a network that reaches $host right now');
    return (reachable, null);
  }

  /// Opens a connection for the http client, after the rules.
  Future<ConnectionTask<Socket>> connect(Uri uri, String? proxyHost, int? proxyPort) async {
    final (found, problem) = await _resolve(uri);
    if (problem != null) throw NotAllowed(problem);
    if (uri.scheme == 'https') return SecureSocket.startConnect(uri.host, uri.port);
    return Socket.startConnect(found.first, uri.port);
  }

  /// An http client that only connects where the rules allow. Redirects
  /// still need turning off per request: a redirect could carry the login
  /// to an allowed address it wasn't meant for.
  http.Client client() => IOClient(HttpClient()
    ..findProxy = ((_) => 'DIRECT')
    // A connection that hasn't opened by now is dropped, not left trying.
    ..connectionTimeout = const Duration(seconds: 10)
    ..connectionFactory = connect);
}

const _public = 'that address is on the internet. plain http only works on your own network or a vpn to it; use https';


/// Carrier-grade NAT's range, 100.64.0.0/10: used by mobile carriers inside
/// their networks and by some VPNs (Tailscale among them) for theirs.
bool isSharedRange(InternetAddress a) {
  final b = a.rawAddress;
  return a.type == InternetAddressType.IPv4 && b[0] == 100 && b[1] >= 64 && b[1] <= 127;
}

/// Whether [a] is inside [net].
bool inSubnet(InternetAddress a, Subnet net) {
  final x = _unmapped(a), n = _unmapped(net.address);
  if (x.type != n.type) return false;
  final bits = net.prefix.clamp(0, x.rawAddress.length * 8);
  final xa = x.rawAddress, na = n.rawAddress;
  for (var i = 0; i < bits ~/ 8; i++) {
    if (xa[i] != na[i]) return false;
  }
  final rest = bits % 8;
  if (rest == 0) return true;
  final mask = (0xff << (8 - rest)) & 0xff;
  return (xa[bits ~/ 8] & mask) == (na[bits ~/ 8] & mask);
}

/// The private block [a] is in, as a range (10.0.0.0/8, 192.168.0.0/16,
/// fc00::/7…), or null.
Subnet? privateBlock(InternetAddress a) {
  final u = _unmapped(a);
  final b = u.rawAddress;
  Subnet block(String at, int prefix) => (address: InternetAddress(at), prefix: prefix);
  if (u.type == InternetAddressType.IPv4) {
    if (b[0] == 10) return block('10.0.0.0', 8);
    if (b[0] == 172 && b[1] >= 16 && b[1] <= 31) return block('172.16.0.0', 12);
    if (b[0] == 192 && b[1] == 168) return block('192.168.0.0', 16);
    if (isSharedRange(u)) return block('100.64.0.0', 10);
    if (b[0] == 169 && b[1] == 254) return block('169.254.0.0', 16);
    return null;
  }
  if ((b[0] & 0xfe) == 0xfc) return block('fc00::', 7);
  if (b[0] == 0xfe && (b[1] & 0xc0) == 0x80) return block('fe80::', 10);
  return null;
}

/// Whether [server] is on a network the phone reaches through [link]:
///
/// - Wi-Fi or ethernet: the server is inside the network of one of the
///   link's addresses (its real size, from Android).
/// - A VPN: the same, or the VPN routes a range inside one private block
///   that holds the server (a VPN to your home network routes
///   192.168.1.0/24; a VPN that carries everything routes 0.0.0.0/0,
///   which doesn't count).
/// - Mobile data, or anything else: never. A private address there is
///   the carrier's network.
///
/// The shared range (100.64/10) only counts through a VPN: elsewhere it's
/// a carrier's or a hotel's.
bool reaches(InternetAddress server, Link link) {
  if (link.kind == LinkKind.mobile || link.kind == LinkKind.other) return false;
  final s = _unmapped(server);
  if (isSharedRange(s) && link.kind != LinkKind.vpn) return false;
  final block = privateBlock(s);
  if (block == null) return false;
  // A network wider than its private block (a /0 or /1) isn't a home one.
  bool fits(Subnet n) => n.prefix >= block.prefix && inSubnet(n.address, block) && inSubnet(s, n);
  if (link.addresses.any(fits)) return true;
  return link.kind == LinkKind.vpn && link.routes.any(fits);
}

InternetAddress _unmapped(InternetAddress a) {
  final b = a.rawAddress;
  if (a.type == InternetAddressType.IPv6 && b.sublist(0, 10).every((x) => x == 0) && b[10] == 0xff && b[11] == 0xff) {
    return InternetAddress.fromRawAddress(b.sublist(12));
  }
  return a;
}

/// Home networks (10.x, 172.16-31.x, 192.168.x), the shared range
/// (100.64-127.x), this phone, link-local, and IPv6's private ranges.
bool isPrivate(InternetAddress a) {
  final b = a.rawAddress;
  if (a.type == InternetAddressType.IPv4) {
    return b[0] == 10 || (b[0] == 172 && b[1] >= 16 && b[1] <= 31) || (b[0] == 192 && b[1] == 168) || isSharedRange(a) || b[0] == 127 || (b[0] == 169 && b[1] == 254);
  }
  if (a.type == InternetAddressType.IPv6) {
    if (a.isLoopback) return true;
    final u = _unmapped(a);
    if (u.type == InternetAddressType.IPv4) return isPrivate(u);
    return (b[0] & 0xfe) == 0xfc || (b[0] == 0xfe && (b[1] & 0xc0) == 0x80); // fc00::/7, fe80::/10
  }
  return false;
}

/// Reads a whole answer, but no more than [maxBytes]: a server (or
/// something pretending to be one) can't fill the phone's memory, also
/// with a compressed answer that grows when unpacked.
Future<http.Response> readCapped(http.StreamedResponse r, {int maxBytes = 20 * 1000 * 1000}) async {
  final bytes = BytesBuilder(copy: false);
  await for (final chunk in r.stream) {
    bytes.add(chunk);
    if (bytes.length > maxBytes) throw const NotAllowed('the server sent far too much');
  }
  return http.Response.bytes(bytes.takeBytes(), r.statusCode, request: r.request, headers: r.headers, isRedirect: r.isRedirect, persistentConnection: r.persistentConnection, reasonPhrase: r.reasonPhrase);
}
