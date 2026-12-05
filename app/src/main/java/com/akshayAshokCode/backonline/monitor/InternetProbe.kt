package com.akshayAshokCode.backonline.monitor

import android.net.Network
import java.net.HttpURLConnection
import java.net.URL

/**
 * One internet check over a given network: loads a public "connection test" page that answers
 * 204 No Content. Android uses the same kind of page to validate networks; BackOnline asks itself
 * because Android does not re-check a network it already validated (see [ConnectionMonitor]).
 *
 * Blocking: call it off the main thread.
 */
object InternetProbe {
    private val urls = listOf(
        // Android's own HTTPS check page
        "https://www.google.com/generate_204",
        // Cloudflare's, for places where Google does not load
        "https://cp.cloudflare.com/generate_204",
    )

    private const val TIMEOUT_MS = 5_000

    /** True when one of the pages answered as expected. A Wi-Fi sign-in page fails the HTTPS check. */
    fun works(network: Network): Boolean = urls.any { url ->
        var connection: HttpURLConnection? = null
        try {
            connection = network.openConnection(URL(url)) as HttpURLConnection
            connection.connectTimeout = TIMEOUT_MS
            connection.readTimeout = TIMEOUT_MS
            connection.useCaches = false
            connection.instanceFollowRedirects = false
            connection.responseCode == HttpURLConnection.HTTP_NO_CONTENT
        } catch (_: Exception) {
            false
        } finally {
            connection?.disconnect()
        }
    }
}
