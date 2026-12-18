import 'dart:io';

/// Thread talks plain http only to addresses on your own networks: the
/// home network and Tailscale. Anything on the public internet needs
/// https, so a mistyped address can't send your sign-in in the open.
///
/// Returns an error to show, or null when the address is fine.
Future<String?> checkAllowed(Uri uri, {Future<List<InternetAddress>> Function(String host)? lookup}) async {
  if (uri.scheme == 'https') return null;
  if (uri.scheme != 'http') return 'addresses start with http:// or https://';
  final host = uri.host;
  if (host.isEmpty) return 'add an address, like 10.96.86.194:2283';
  final literal = InternetAddress.tryParse(host);
  if (literal != null) return isPrivate(literal) ? null : _public;
  // A name (like byte.local): look it up and check where it points.
  try {
    final found = await (lookup ?? InternetAddress.lookup)(host).timeout(const Duration(seconds: 3));
    if (found.isEmpty) return "can't find $host";
    return found.every(isPrivate) ? null : _public;
  } on Object {
    return "can't find $host";
  }
}

const _public = 'that address is on the internet. plain http only works on your home network or tailscale; use https';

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
