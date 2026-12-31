package no.vegard.treningsapp

import android.Manifest
import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock
import java.io.File
import java.util.Locale

/**
 * Turen som tas opp. Alt skrives rett til en fil, så ingenting går tapt om
 * appen lukkes. Første linje er det lib/trip.dart sendte ved start. Resten er:
 *   l,tid,bredde,lengde,nøyaktighet,høyde   en posisjon
 *   p,tid  r,tid                            pause og fortsett
 *   g,tid                                   opptaket var borte en stund
 */
object Trip {
    // Mappen er holdt utenfor sikkerhetskopier til skyen.
    private fun file(context: Context) = File(context.noBackupFilesDir, "tur.txt")
    private var cache: MutableList<String>? = null

    @Synchronized
    private fun lines(context: Context): MutableList<String> = cache
        ?: (file(context).takeIf(File::exists)?.readLines()?.filter(String::isNotBlank)
            ?: emptyList()).toMutableList().also { cache = it }

    @Synchronized
    fun begin(context: Context, header: String) {
        file(context).writeText(header + "\n")
        cache = mutableListOf(header)
    }

    @Synchronized
    fun add(context: Context, line: String) {
        val all = lines(context)
        if (all.isEmpty()) return
        file(context).appendText(line + "\n")
        all.add(line)
    }

    @Synchronized
    fun read(context: Context, from: Int): Map<String, Any?> {
        val all = lines(context)
        return mapOf(
            "on" to TripService.on,
            "lines" to all.drop(from),
            "last" to last(context))
    }

    @Synchronized
    fun clear(context: Context) {
        file(context).delete()
        cache = mutableListOf()
    }

    @Synchronized
    fun paused(context: Context) =
        lines(context).lastOrNull { it.startsWith("p,") || it.startsWith("r,") }
            ?.startsWith("p,") ?: false

    @Synchronized
    fun active(context: Context) = lines(context).isNotEmpty()

    @Synchronized
    fun name(context: Context) = runCatching {
        org.json.JSONObject(lines(context).first()).getString("name")
    }.getOrDefault("Tur")

    fun allowed(context: Context) =
        context.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED

    fun gpsOn(context: Context) = context.getSystemService(LocationManager::class.java)
        .isProviderEnabled(LocationManager.GPS_PROVIDER)

    /** Siste kjente sted, så kartet kan åpnes der før GPS-en har funnet deg. */
    @SuppressLint("MissingPermission")
    private fun last(context: Context): List<Double>? {
        if (!allowed(context)) return null
        val lm = context.getSystemService(LocationManager::class.java)
        return runCatching {
            lm.getProviders(true).mapNotNull(lm::getLastKnownLocation)
                .maxByOrNull(Location::getTime)?.let { listOf(it.latitude, it.longitude) }
        }.getOrNull()
    }
}

/** Holder GPS-en i gang mens skjermen er av. */
class TripService : Service(), LocationListener {
    companion object {
        const val ID = 3
        @Volatile var on = false

        fun start(context: Context) {
            val i = Intent(context, TripService::class.java)
            if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(i)
            else context.startService(i)
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, TripService::class.java))
        }
    }

    private var listening = false
    private var wake: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            if (Build.VERSION.SDK_INT >= 29)
                startForeground(ID, notification(), ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION)
            else startForeground(ID, notification())
        } catch (e: RuntimeException) {
            // Android lar ikke GPS-en starte igjen i bakgrunnen. Appen gjør det
            // når den åpnes.
            stopSelf()
            return START_NOT_STICKY
        }
        if (!Trip.active(this) || !Trip.allowed(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (!on && intent == null) Trip.add(this, "g,${System.currentTimeMillis()}")
        on = true
        listen(!Trip.paused(this))
        return START_STICKY
    }

    @SuppressLint("MissingPermission", "WakelockTimeout")
    private fun listen(want: Boolean) {
        if (want == listening) return
        val lm = getSystemService(LocationManager::class.java)
        if (want) {
            wake = (wake ?: getSystemService(PowerManager::class.java)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "treningsapp:tur")
                .apply { setReferenceCounted(false) }).also { it.acquire() }
            try {
                lm.requestLocationUpdates(LocationManager.GPS_PROVIDER, 1000L, 0f, this)
            } catch (e: IllegalArgumentException) {
                stopSelf() // Telefonen har ikke GPS.
                return
            }
        } else {
            lm.removeUpdates(this)
            wake?.release()
        }
        listening = want
    }

    override fun onLocationChanged(l: Location) {
        // Tiden posisjonen ble målt, også når flere kommer samlet.
        val t = System.currentTimeMillis() -
            (SystemClock.elapsedRealtimeNanos() - l.elapsedRealtimeNanos) / 1_000_000
        Trip.add(this, String.format(Locale.US, "l,%d,%.6f,%.6f,%.0f,%s", t,
            l.latitude, l.longitude, if (l.hasAccuracy()) l.accuracy else 99f,
            if (l.hasAltitude()) String.format(Locale.US, "%.1f", l.altitude) else ""))
    }

    // Må finnes på Android 10 og eldre.
    override fun onProviderEnabled(provider: String) {}
    override fun onProviderDisabled(provider: String) {}
    @Deprecated("Deprecated in Java")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}

    override fun onDestroy() {
        listen(false)
        on = false
        super.onDestroy()
    }

    @Suppress("DEPRECATION")
    private fun notification(): Notification {
        val nm = getSystemService(NotificationManager::class.java)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(NotificationChannel(
                "tur", "Tur som tas opp", NotificationManager.IMPORTANCE_LOW))
            Notification.Builder(this, "tur")
        } else Notification.Builder(this)
        val open = PendingIntent.getActivity(this, ID,
            packageManager.getLaunchIntentForPackage(packageName)!!.putExtra("open", "tur"),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        return builder
            .setSmallIcon(R.drawable.ic_stat)
            .setContentTitle(Trip.name(this))
            .setContentText(if (Trip.paused(this)) "Pause. Trykk for å fortsette."
                else "Turen tas opp. Trykk for å se kartet.")
            .setContentIntent(open)
            .setOngoing(true)
            .build()
    }
}
