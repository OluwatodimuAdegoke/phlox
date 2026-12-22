package io.github.oluwatodimuadegoke.phlox

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.wifi.WifiManager
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * What Phlox's connection rules need from Android ("phlox/wifi"):
 *
 * - "now": the Wi-Fi network the phone is on, for addresses locked to a
 *   Wi-Fi. Null when not on Wi-Fi, else "name" (null when Android won't
 *   say) and "why" when it won't: "permission", "precise", "off" or
 *   "hidden" (in the background).
 *
 *   Android only gives an app the Wi-Fi's name with precise location
 *   allowed and turned on, and in the background only with location
 *   allowed all the time. So each name read is kept with the connection it
 *   was read on (Android's id for it, which needs no location): while the
 *   phone stays on that same connection, the name is known in the
 *   background too. A reconnect gets a new id, and the name is unknown
 *   again until Phlox is opened.
 *
 * - "links": each network's addresses with their real size (prefix), and
 *   its kind (wifi, ethernet, vpn, mobile, other); a VPN's routes too.
 *
 * - "locationSettings": opens Android's location settings.
 */
object WifiNow {
    // What Android gives instead of the real name when it hides it.
    private const val HIDDEN_NAME = "<unknown ssid>"
    private const val PREFS = "phlox_wifi"

    private fun cm(context: Context) = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager

    /** The Wi-Fi connection the phone uses (also under a VPN); null when not on Wi-Fi. */
    private fun wifiNetwork(cm: ConnectivityManager): Network? {
        @Suppress("DEPRECATION")
        val wifi = cm.allNetworks.filter { n ->
            val caps = cm.getNetworkCapabilities(n)
            caps != null && caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) && !caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)
        }
        if (wifi.size <= 1) return wifi.firstOrNull()
        // Some phones are on two Wi-Fi networks at once: the main one is the
        // one Android uses, and the one it reports the name of.
        cm.activeNetwork?.let { if (it in wifi) return it }
        // Under a VPN: the one that carries the internet (a second one is
        // local only).
        return wifi.firstOrNull {
            val caps = cm.getNetworkCapabilities(it)
            caps != null && caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) && caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
        } ?: wifi.first()
    }

    private fun locationOn(context: Context): Boolean {
        val lm = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            lm.isLocationEnabled
        } else {
            @Suppress("DEPRECATION")
            Settings.Secure.getInt(context.contentResolver, Settings.Secure.LOCATION_MODE, 0) != 0
        }
    }

    /** The Wi-Fi's name, or why Android won't say. */
    private fun nameNow(context: Context): Pair<String?, String?> {
        val granted = { p: String -> context.checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED }
        if (!granted(Manifest.permission.ACCESS_FINE_LOCATION)) {
            return null to if (granted(Manifest.permission.ACCESS_COARSE_LOCATION)) "precise" else "permission"
        }
        if (!locationOn(context)) return null to "off"
        val wifi = context.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager ?: return null to "hidden"
        @Suppress("DEPRECATION")
        val name = wifi.connectionInfo?.ssid?.removeSurrounding("\"")
        return if (name.isNullOrEmpty() || name == HIDDEN_NAME) null to "hidden" else name to null
    }

    // Connection ids start over after a restart: one kept from before means nothing.
    private fun boot(context: Context): Int = Settings.Global.getInt(context.contentResolver, Settings.Global.BOOT_COUNT, -1)

    fun read(context: Context): Map<String, String?>? {
        val cm = cm(context) ?: return null
        val id = wifiNetwork(cm)?.networkHandle ?: return null
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val boot = boot(context)
        val (name, why) = nameNow(context)
        if (name != null) {
            if (prefs.getLong("connection", 0) != id || prefs.getInt("boot", -2) != boot || prefs.getString("name", null) != name) {
                prefs.edit().putLong("connection", id).putInt("boot", boot).putString("name", name).apply()
            }
            return mapOf("name" to name)
        }
        val same = boot != -1 && prefs.getInt("boot", -2) == boot && prefs.getLong("connection", 0) == id
        val kept = if (same) prefs.getString("name", null) else null
        return if (kept != null) mapOf("name" to kept) else mapOf("name" to null, "why" to why)
    }

    fun links(context: Context): List<Map<String, Any?>> {
        val cm = cm(context) ?: return emptyList()
        val out = mutableListOf<Map<String, Any?>>()
        @Suppress("DEPRECATION")
        for (n in cm.allNetworks) {
            val caps = cm.getNetworkCapabilities(n) ?: continue
            val props = cm.getLinkProperties(n) ?: continue
            val kind = when {
                caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN) -> "vpn"
                caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "wifi"
                caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "ethernet"
                caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "mobile"
                else -> "other"
            }
            out.add(mapOf(
                "name" to (props.interfaceName ?: ""),
                "kind" to kind,
                "addresses" to props.linkAddresses.mapNotNull { a -> a.address.hostAddress?.substringBefore('%')?.let { listOf(it, a.prefixLength) } },
                "routes" to props.routes.mapNotNull { r -> r.destination.address.hostAddress?.substringBefore('%')?.let { listOf(it, r.destination.prefixLength) } },
            ))
        }
        return out
    }

    fun register(messenger: BinaryMessenger, context: Context) {
        MethodChannel(messenger, "phlox/wifi").setMethodCallHandler { call, result ->
            when (call.method) {
                // Not on Wi-Fi and "can't tell" differ: an error says neither.
                "now" -> runCatching { read(context) }.fold({ result.success(it) }, { result.error("wifi", it.message, null) })
                "links" -> runCatching { links(context) }.fold({ result.success(it) }, { result.error("links", it.message, null) })
                "locationSettings" -> {
                    runCatching {
                        context.startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
