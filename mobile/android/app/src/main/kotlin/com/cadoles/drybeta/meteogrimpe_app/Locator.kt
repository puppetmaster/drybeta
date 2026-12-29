package com.cadoles.drybeta.meteogrimpe_app

import android.Manifest.permission.ACCESS_COARSE_LOCATION
import android.Manifest.permission.ACCESS_FINE_LOCATION
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager.PERMISSION_GRANTED
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import io.flutter.plugin.common.MethodChannel

/**
 * Donne la position par la localisation intégrée à Android, sans les services Google.
 *
 * Une seule demande à la fois. Codes d'erreur : disabled, denied, blocked, unavailable.
 */
class Locator(private val activity: Activity) {
    private val manager = activity.getSystemService(Context.LOCATION_SERVICE) as LocationManager
    private val handler = Handler(Looper.getMainLooper())
    private var pending: MethodChannel.Result? = null

    // Toutes les méthodes sont écrites : avant Android 11, elles n'ont pas de version par défaut.
    private val listener = object : LocationListener {
        override fun onLocationChanged(location: Location) = succeed(location)

        override fun onProviderEnabled(provider: String) {}

        override fun onProviderDisabled(provider: String) {}

        @Deprecated("Appelée par Android 9 et antérieurs")
        override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
    }

    fun locate(result: MethodChannel.Result) {
        if (pending != null) {
            result.error("unavailable", "Une demande est déjà en cours", null)
            return
        }
        pending = result
        when {
            !isEnabled() -> fail("disabled")
            isGranted() -> listen()
            else -> activity.requestPermissions(
                arrayOf(ACCESS_FINE_LOCATION, ACCESS_COARSE_LOCATION),
                PERMISSION_REQUEST,
            )
        }
    }

    fun onPermissionResult(grantResults: IntArray) {
        when {
            pending == null -> return
            // la position approximative suffit pour la météo
            isGranted() -> listen()
            // tableau vide : la question a été interrompue, sans réponse
            grantResults.isEmpty() ||
                activity.shouldShowRequestPermissionRationale(ACCESS_COARSE_LOCATION) -> fail("denied")
            else -> fail("blocked")
        }
    }

    fun stop() {
        handler.removeCallbacksAndMessages(null)
        manager.removeUpdates(listener)
        pending = null
    }

    private fun isEnabled(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            manager.isLocationEnabled
        } else {
            manager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
        }

    private fun isGranted(): Boolean =
        listOf(ACCESS_FINE_LOCATION, ACCESS_COARSE_LOCATION)
            .any { activity.checkSelfPermission(it) == PERMISSION_GRANTED }

    /** Rend une position récente s'il y en a une, sinon la première reçue. */
    private fun listen() {
        try {
            val providers = manager.getProviders(true) - LocationManager.PASSIVE_PROVIDER
            val last = manager.getProviders(true)
                .mapNotNull { manager.getLastKnownLocation(it) }
                .maxByOrNull { it.elapsedRealtimeNanos }
            if (last != null && ageMs(last) < MAX_AGE_MS) {
                succeed(last)
                return
            }
            if (providers.isEmpty()) {
                fail("unavailable")
                return
            }
            handler.postDelayed({ fail("unavailable") }, TIMEOUT_MS)
            providers.forEach {
                manager.requestLocationUpdates(it, 0L, 0f, listener, Looper.getMainLooper())
            }
        } catch (_: SecurityException) {
            fail("denied")
        }
    }

    private fun ageMs(location: Location): Long =
        SystemClock.elapsedRealtime() - location.elapsedRealtimeNanos / 1_000_000

    private fun succeed(location: Location) {
        val result = pending
        stop()
        result?.success(mapOf("latitude" to location.latitude, "longitude" to location.longitude))
    }

    private fun fail(code: String) {
        val result = pending
        stop()
        result?.error(code, null, null)
    }

    companion object {
        const val PERMISSION_REQUEST = 4201
        private const val MAX_AGE_MS = 5 * 60 * 1000L
        private const val TIMEOUT_MS = 30 * 1000L
    }
}
