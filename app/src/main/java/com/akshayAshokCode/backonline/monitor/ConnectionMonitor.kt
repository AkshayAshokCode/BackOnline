package com.akshayAshokCode.backonline.monitor

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.database.ContentObserver
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.telephony.TelephonyManager
import androidx.core.content.ContextCompat
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

/**
 * Which connection BackOnline watches — chosen automatically, never asked:
 * - HOME: Wi-Fi or Ethernet. Used when Wi-Fi is switched on, when Ethernet is present, or on devices
 *   without mobile data (e.g. TVs). Wi-Fi switched on means the user expects Wi-Fi even while it is
 *   not connected (router without power).
 * - MOBILE: mobile data, when Wi-Fi is switched off on a phone.
 */
enum class Watched { HOME, MOBILE }

/** The network type actually carrying (or last seen for) the watched connection. */
enum class Medium { WIFI, ETHERNET, MOBILE }

enum class InternetStatus {
    CHECKING,        // Android says online; BackOnline's own check has not answered yet
    ONLINE,          // the internet works: Android validated it and BackOnline's own check got through
    SIGN_IN_NEEDED,  // hotel / café / airport Wi-Fi waiting for its sign-in page (captive portal)
    NO_INTERNET,     // connected, but the internet does not work (router up, provider down)
    DISCONNECTED     // not connected
}

/** Something the user must change before the watched connection can ever come back. */
enum class Blocker {
    WIFI_OFF,      // Wi-Fi off on a device with no other way to connect
    AIRPLANE_MODE, // watching mobile data, but airplane mode is on
    MOBILE_DATA_OFF // watching mobile data (Wi-Fi is off), but mobile data is switched off too
}

data class ConnectionState(
    val watched : Watched,
    val status  : InternetStatus,
    val medium  : Medium?,
    val blocker : Blocker? = null
)

/**
 * Watches Wi-Fi, Ethernet and mobile networks and reports the state of the watched connection.
 * [onChange] is called on the main thread, and only when the state changes.
 *
 * Android's "validated" alone is not enough to say "online": Android checks a network when it
 * connects, then keeps it validated until apps' traffic fails. On an idle phone whose router is up
 * but whose provider is down, Wi-Fi can stay "validated" for a long time. So a validated network
 * counts as online only after [InternetProbe] got through on it, and it is checked again every 30 s.
 * When the check fails, Android is told, so it re-checks too.
 */
class ConnectionMonitor(
    context: Context,
    private val onChange: (ConnectionState) -> Unit
) {
    private val appContext = context.applicationContext
    private val connectivityManager = appContext.getSystemService(ConnectivityManager::class.java)
    private val mainHandler = Handler(Looper.getMainLooper())

    // Written on the connectivity thread, read on main.
    private val networks = ConcurrentHashMap<Network, TrackedNetwork>()

    /** BackOnline's own check per validated network: true works, false failed, absent not checked yet. */
    private val probed = ConcurrentHashMap<Network, Boolean>()
    private val probing = ConcurrentHashMap.newKeySet<Network>()

    private var lastState: ConnectionState? = null
    private var isRunning = false
    /** Changes on every start, so a check that began before a stop is ignored */
    @Volatile private var run = 0

    private val callback = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) {
            // API 24–25 does not always follow up with onCapabilitiesChanged, so read them here
            track(network, connectivityManager.getNetworkCapabilities(network))
        }

        override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) {
            track(network, capabilities)
        }

        override fun onLost(network: Network) {
            networks.remove(network)
            probed.remove(network)
            publish()
        }
    }

    // Wi-Fi or airplane mode switched — changes which connection is watched
    private val settingsReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) = publish()
    }

    /**
     * Mobile data switched on or off. With no mobile signal there is no network to appear or vanish,
     * so the network callback would not notice. The per-SIM switch is "mobile_data<subId>", so this
     * watches every global setting; publish() only reports real state changes.
     */
    private val settingsObserver = object : ContentObserver(mainHandler) {
        override fun onChange(selfChange: Boolean) = publish()
    }

    /**
     * Every 30 s:
     * - validated networks: check them again ourselves, to notice the internet dropping while the
     *   network stays connected (Android would not notice on an idle device).
     * - connected without internet: Android re-checks with growing gaps (up to minutes), so the alert
     *   could be minutes late after the provider comes back. Ask it for a re-check.
     */
    private val recheck = object : Runnable {
        override fun run() {
            if (!isRunning) return
            val watched = watchedOf(appContext, networks.values)
            networks.filterValues { it.watched == watched }.forEach { (network, tracked) ->
                when {
                    tracked.validated -> probe(network)
                    // "true" on an unvalidated network is what triggers a re-check: Android only
                    // re-evaluates when an app's report disagrees with its current result.
                    !tracked.captive -> report(network, works = true)
                }
            }
            mainHandler.postDelayed(this, RECHECK_INTERVAL_MS)
        }
    }

    /** Checks [network] in the background, then publishes. A failure is reported to Android. */
    private fun probe(network: Network) {
        if (!probing.add(network)) return
        val startedRun = run
        // Slow to fail (DNS timing out): do not show "Checking" for long. A late success still counts.
        mainHandler.postDelayed({
            if (isRunning && network in probing && probed[network] == null && networks[network]?.validated == true) {
                probed[network] = false
                publish()
            }
        }, PROBE_DEADLINE_MS)
        probeExecutor.execute {
            val works = InternetProbe.works(network)
            probing.remove(network)
            if (startedRun != run || !isRunning || networks[network]?.validated != true) return@execute
            probed[network] = works
            // "false" on a validated network makes Android re-check it, so the system agrees with us
            if (!works) report(network, works = false)
            publish()
        }
    }

    private fun report(network: Network, works: Boolean) {
        try {
            connectivityManager.reportNetworkConnectivity(network, works)
        } catch (_: SecurityException) {
            // Some OEM builds restrict this — the system's own re-checks still apply
        }
    }

    fun start() {
        if (isRunning) return
        isRunning = true
        run++
        lastState = null
        networks.clear()
        probed.clear()
        probing.clear()
        networks.putAll(currentNetworks(connectivityManager))
        networks.filterValues { it.validated }.keys.forEach(::probe)
        val request = NetworkRequest.Builder()
            .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .build()
        connectivityManager.registerNetworkCallback(request, callback)
        ContextCompat.registerReceiver(
            appContext,
            settingsReceiver,
            IntentFilter().apply {
                addAction(WifiManager.WIFI_STATE_CHANGED_ACTION)
                addAction(Intent.ACTION_AIRPLANE_MODE_CHANGED)
            },
            ContextCompat.RECEIVER_NOT_EXPORTED
        )
        appContext.contentResolver.registerContentObserver(
            Settings.Global.CONTENT_URI, true, settingsObserver
        )
        publish()
        mainHandler.postDelayed(recheck, RECHECK_INTERVAL_MS)
    }

    fun stop() {
        if (!isRunning) return
        isRunning = false
        mainHandler.removeCallbacks(recheck)
        try {
            connectivityManager.unregisterNetworkCallback(callback)
        } catch (_: IllegalArgumentException) {
            // already unregistered
        }
        appContext.contentResolver.unregisterContentObserver(settingsObserver)
        try {
            appContext.unregisterReceiver(settingsReceiver)
        } catch (_: IllegalArgumentException) {
            // already unregistered
        }
        networks.clear()
        probed.clear()
    }

    private fun track(network: Network, capabilities: NetworkCapabilities?) {
        val tracked = capabilities?.let { trackedNetworkOf(it) }
        val wasValidated = networks[network]?.validated == true
        if (tracked == null) networks.remove(network) else networks[network] = tracked
        if (tracked?.validated == true) {
            // Newly validated (connected, or Android says the internet is back): check it now
            if (!wasValidated) {
                probed.remove(network)
                probe(network)
            }
        } else {
            probed.remove(network)
        }
        publish()
    }

    private fun publish() {
        val verified = networks.map { (network, tracked) ->
            when {
                !tracked.validated -> tracked
                // Our own check failed: the internet does not work, whatever Android still says
                probed[network] == false -> tracked.copy(validated = false)
                probed[network] == null -> tracked.copy(checking = true)
                else -> tracked
            }
        }
        val state = stateOf(appContext, verified)
        mainHandler.post {
            if (!isRunning || state == lastState) return@post
            lastState = state
            onChange(state)
        }
    }

    private data class TrackedNetwork(
        val medium    : Medium,
        val validated : Boolean,
        val captive   : Boolean,
        /** Validated by Android, waiting for BackOnline's own check */
        val checking  : Boolean = false
    ) {
        val watched get() = if (medium == Medium.MOBILE) Watched.MOBILE else Watched.HOME
    }

    companion object {
        private const val RECHECK_INTERVAL_MS = 30_000L
        private const val PROBE_DEADLINE_MS = 8_000L

        /** Checks run here: they block for up to a few seconds each. */
        private val probeExecutor = Executors.newCachedThreadPool()

        /**
         * One-off synchronous answer from Android alone, for the tile and the boot receiver. Its
         * ONLINE may be out of date (see the class comment); screens show [InternetStatus.CHECKING]
         * until the monitor's own check answers.
         */
        fun snapshot(context: Context): ConnectionState {
            val app = context.applicationContext
            val cm = app.getSystemService(ConnectivityManager::class.java)
            return stateOf(app, currentNetworks(cm).values)
        }

        fun isWifiEnabled(context: Context): Boolean =
            context.applicationContext.getSystemService(WifiManager::class.java)?.isWifiEnabled == true

        /** True when the device can connect in any of the ways BackOnline watches. */
        fun isSupported(context: Context): Boolean {
            val pm = context.packageManager
            return pm.hasSystemFeature(PackageManager.FEATURE_WIFI) ||
                pm.hasSystemFeature(PackageManager.FEATURE_ETHERNET) ||
                hasMobileData(context)
        }

        private fun hasMobileData(context: Context): Boolean =
            context.packageManager.hasSystemFeature(PackageManager.FEATURE_TELEPHONY)

        private fun hasEthernet(context: Context): Boolean =
            context.packageManager.hasSystemFeature(PackageManager.FEATURE_ETHERNET)

        private fun isAirplaneModeOn(context: Context): Boolean =
            Settings.Global.getInt(context.contentResolver, Settings.Global.AIRPLANE_MODE_ON, 0) != 0

        /**
         * The user switched mobile data off. Needs no extra permission on API 26+ (ACCESS_NETWORK_STATE).
         * Turning it on or off adds or removes the mobile network, so the network callback re-publishes.
         */
        private fun isMobileDataOff(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
            val telephony = context.getSystemService(TelephonyManager::class.java) ?: return false
            return try {
                !telephony.isDataEnabled
            } catch (_: SecurityException) {
                false
            }
        }

        private fun watchedOf(context: Context, tracked: Collection<TrackedNetwork>): Watched {
            val ethernetPresent = tracked.any { it.medium == Medium.ETHERNET }
            return if (isWifiEnabled(context) || ethernetPresent || !hasMobileData(context)) Watched.HOME
            else Watched.MOBILE
        }

        private fun stateOf(context: Context, tracked: Collection<TrackedNetwork>): ConnectionState {
            val watched = watchedOf(context, tracked)
            val candidates = tracked.filter { it.watched == watched }
            val status = when {
                candidates.any { it.validated && !it.checking } -> InternetStatus.ONLINE
                candidates.any { it.checking } -> InternetStatus.CHECKING
                candidates.any { it.captive } -> InternetStatus.SIGN_IN_NEEDED
                candidates.isNotEmpty() -> InternetStatus.NO_INTERNET
                else -> InternetStatus.DISCONNECTED
            }
            // Prefer the network that works; Ethernet over Wi-Fi when both do
            val preferred = candidates.filter { it.validated }.ifEmpty { candidates }
            val medium = when {
                preferred.any { it.medium == Medium.ETHERNET } -> Medium.ETHERNET
                preferred.any { it.medium == Medium.WIFI } -> Medium.WIFI
                watched == Watched.MOBILE -> Medium.MOBILE
                else -> null
            }
            val blocker = when {
                // A wired TV whose router is off loses its Ethernet link too: that must not block arming
                watched == Watched.HOME && !isWifiEnabled(context) && !hasEthernet(context) &&
                    candidates.isEmpty() -> Blocker.WIFI_OFF
                watched == Watched.MOBILE && isAirplaneModeOn(context) -> Blocker.AIRPLANE_MODE
                watched == Watched.MOBILE && candidates.isEmpty() && isMobileDataOff(context) -> Blocker.MOBILE_DATA_OFF
                else -> null
            }
            return ConnectionState(watched, status, medium, blocker)
        }

        private fun trackedNetworkOf(caps: NetworkCapabilities): TrackedNetwork? {
            if (!caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) return null
            val medium = when {
                caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> Medium.ETHERNET
                caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> Medium.WIFI
                caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> Medium.MOBILE
                else -> return null // Bluetooth tethering, VPN-only: not watched
            }
            return TrackedNetwork(
                medium    = medium,
                validated = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED),
                captive   = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_CAPTIVE_PORTAL)
            )
        }

        @Suppress("DEPRECATION") // allNetworks is still the only synchronous way to list networks
        private fun currentNetworks(cm: ConnectivityManager): Map<Network, TrackedNetwork> =
            cm.allNetworks.mapNotNull { network ->
                cm.getNetworkCapabilities(network)?.let { trackedNetworkOf(it) }?.let { network to it }
            }.toMap()
    }
}
