import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

/// How the phone is connected right now: wi-fi (or ethernet), mobile
/// data, and whether a VPN (Tailscale) is on.
typedef Links = ({bool wifi, bool vpn});

/// The phone's links, from Android. Null when they can't be read (no
/// plugin, as in tests): then only the address itself is checked.
Future<Links?> phoneLinks() async {
  try {
    final r = await Connectivity().checkConnectivity();
    return (wifi: r.contains(ConnectivityResult.wifi) || r.contains(ConnectivityResult.ethernet), vpn: r.contains(ConnectivityResult.vpn));
  } on Object {
    return null;
  }
}

/// Phlox talks plain http only to addresses on your own networks, over a
/// link that reaches them privately:
/// - Tailscale addresses (100.64–127.x, fd7a:115c:a1e0::) only while the
///   VPN is on. Without it, 100.64/10 is also what mobile carriers use
///   inside their own networks, and the request would go there.
/// - Home addresses (10.x, 172.16–31.x, 192.168.x) only on wi-fi (or a
///   VPN), never straight over mobile data.
/// Anything on the public internet needs https, so a mistyped address
/// can't send your sign-in in the open.
///
/// Returns an error to show, or null when the address is fine.
Future<String?> checkAllowed(Uri uri, {Future<List<InternetAddress>> Function(String host)? lookup, Future<Links?> Function()? links}) async {
  if (uri.scheme == 'https') return null;
  if (uri.scheme != 'http') return 'addresses start with http:// or https://';
  final host = uri.host;
  if (host.isEmpty) return 'add an address, like 192.168.1.20:2283';
  final List<InternetAddress> found;
  final literal = InternetAddress.tryParse(host);
  if (literal != null) {
    found = [literal];
  } else {
    // A name (like photos.local): look it up and check where it points.
    try {
      found = await (lookup ?? InternetAddress.lookup)(host).timeout(const Duration(seconds: 3));
    } on Object {
      return "can't find $host";
    }
    if (found.isEmpty) return "can't find $host";
  }
  if (!found.every(isPrivate)) return _public;
  if (found.every((a) => a.isLoopback)) return null;
  final link = await (links ?? phoneLinks)();
  if (link == null) return null;
  if (found.any(isTailscale)) return link.vpn ? null : 'tailscale is off. turn it on to reach your server away from home';
  return link.wifi || link.vpn ? null : 'plain http to your home address only works on wi-fi';
}

const _public = 'that address is on the internet. plain http only works on your home network or a vpn like tailscale; use https';

/// Tailscale's ranges: 100.64.0.0/10 and fd7a:115c:a1e0::/48.
bool isTailscale(InternetAddress a) {
  final b = a.rawAddress;
  if (a.type == InternetAddressType.IPv4) return b[0] == 100 && b[1] >= 64 && b[1] <= 127;
  return b.length == 16 && b[0] == 0xfd && b[1] == 0x7a && b[2] == 0x11 && b[3] == 0x5c && b[4] == 0xa1 && b[5] == 0xe0;
}

/// Home networks (10.x, 172.16-31.x, 192.168.x), Tailscale (100.64-127.x
/// and fd7a:115c:a1e0::), this phone, and link-local addresses.
bool isPrivate(InternetAddress a) {
  final b = a.rawAddress;
  if (a.type == InternetAddressType.IPv4) {
    return b[0] == 10 ||
        (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
        (b[0] == 192 && b[1] == 168) ||
        (b[0] == 100 && b[1] >= 64 && b[1] <= 127) ||
        b[0] == 127 ||
        (b[0] == 169 && b[1] == 254);
  }
  if (a.type == InternetAddressType.IPv6) {
    if (a.isLoopback) return true;
    // IPv4 written as IPv6 (::ffff:10.0.0.1).
    final mapped = b.sublist(0, 10).every((x) => x == 0) && b[10] == 0xff && b[11] == 0xff;
    if (mapped) return isPrivate(InternetAddress.fromRawAddress(b.sublist(12)));
    return (b[0] & 0xfe) == 0xfc || (b[0] == 0xfe && (b[1] & 0xc0) == 0x80); // fc00::/7, fe80::/10
  }
  return false;
}
