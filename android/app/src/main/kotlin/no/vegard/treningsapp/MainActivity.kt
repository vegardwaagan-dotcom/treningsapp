package no.vegard.treningsapp

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.media.ToneGenerator
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.lang.ref.WeakReference
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    companion object {
        /** Sant når appen vises. Da piper appen selv i stedet for å varsle. */
        @Volatile var visible = false

        private const val ASK_INSTALL = 7
        private const val PICK_FOLDER = 8
        private const val PICK_FILE = 9
        private const val ASK_LOCATION = 11

        var current: WeakReference<MainActivity>? = null
    }

    override fun onResume() {
        super.onResume()
        visible = true
        current = WeakReference(this)
        getSystemService(NotificationManager::class.java).apply {
            cancel(RestReceiver.ID)
            cancel(Intervals.ID)
        }
    }

    /** Det et varsel ber appen om å åpne. Leses én gang. */
    private fun opened(): String? {
        val i = intent ?: return null
        if (i.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        return i.getStringExtra("open").also { i.removeExtra("open") }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }

    override fun onDestroy() {
        if (current?.get() === this) current = null
        health.close()
        super.onDestroy()
    }

    override fun onPause() {
        visible = false
        super.onPause()
    }

    private val health by lazy { Health(this) }

    private var permissionReply: MethodChannel.Result? = null

    private fun canInstall() =
        Build.VERSION.SDK_INT < 26 || packageManager.canRequestPackageInstalls()

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == Health.ASK) health.asked()
        if (requestCode == ASK_INSTALL) {
            permissionReply?.success(canInstall())
            permissionReply = null
        }
        if (requestCode == PICK_FOLDER || requestCode == PICK_FILE) {
            val reply = pickReply ?: return
            pickReply = null
            val uri = data?.data
            if (resultCode != RESULT_OK || uri == null) return reply.success(null)
            background(reply) {
                if (requestCode == PICK_FOLDER) Backup.keep(applicationContext, uri)
                else Backup.read(applicationContext, uri)
            }
        }
    }

    private var pickReply: MethodChannel.Result? = null

    /** Filer kan ligge i skyen, så de leses og skrives utenfor hovedtråden. */
    private fun background(reply: MethodChannel.Result, work: () -> Any?) {
        thread {
            val r = runCatching(work)
            runOnUiThread {
                r.fold({ reply.success(it) }, { reply.error("fil", it.message, null) })
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun pick(reply: MethodChannel.Result, code: Int, intent: Intent) {
        pickReply?.success(null)
        pickReply = reply
        try {
            startActivityForResult(intent, code)
        } catch (e: android.content.ActivityNotFoundException) {
            pickReply = null
            reply.error("fil", e.message, null)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == Health.ASK) health.asked()
        // Varselet om turen vises ikke før det er lov.
        if (requestCode == 1 && TripService.on) TripService.start(this)
        if (requestCode == ASK_LOCATION) {
            locationReply?.success(locationState())
            locationReply = null
        }
    }

    private var locationReply: MethodChannel.Result? = null

    /** «ok», «denied», «blocked» når Android ikke vil spørre igjen, eller «off». */
    private fun locationState() = when {
        !Trip.allowed(this) ->
            if (shouldShowRequestPermissionRationale(Manifest.permission.ACCESS_FINE_LOCATION))
                "denied" else "blocked"
        !Trip.gpsOn(this) -> "off"
        else -> "ok"
    }

    private fun restIntent() = PendingIntent.getBroadcast(
        this, 0, Intent(this, RestReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "treningsapp/health")
            .setMethodCallHandler { call, result -> health.handle(call, result) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "treningsapp/native")
            .setMethodCallHandler { call, result ->
                val alarms = getSystemService(AlarmManager::class.java)
                when (call.method) {
                    "keepOn" -> {
                        if (call.arguments == true)
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        result.success(null)
                    }
                    "askNotifications" -> {
                        if (Build.VERSION.SDK_INT >= 33)
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
                        result.success(null)
                    }
                    "scheduleRest" -> {
                        val at = (call.arguments as Number).toLong()
                        if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms())
                            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, restIntent())
                        else alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, restIntent())
                        result.success(null)
                    }
                    "cancelRest" -> {
                        alarms.cancel(restIntent())
                        result.success(null)
                    }
                    // Egen fil, som er holdt utenfor sikkerhetskopier.
                    "garminKey" -> result.success(
                        getSharedPreferences("garmin", Context.MODE_PRIVATE).getString("key", null))
                    "setGarminKey" -> {
                        getSharedPreferences("garmin", Context.MODE_PRIVATE).edit()
                            .putString("key", call.arguments as String?).apply()
                        result.success(null)
                    }
                    "openUrl" -> {
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(call.arguments as String)))
                            result.success(null)
                        } catch (e: android.content.ActivityNotFoundException) {
                            result.error("openUrl", e.message, null)
                        }
                    }
                    "setReminders" -> {
                        Reminders.set(applicationContext, call.arguments as String)
                        result.success(null)
                    }
                    "setIntervals" -> {
                        Intervals.set(applicationContext, call.arguments as String)
                        result.success(null)
                    }
                    "sound" -> {
                        if (visible) Intervals.play(applicationContext, call.arguments as String)
                        result.success(null)
                    }
                    "opened" -> result.success(opened())
                    "widget" -> {
                        NextWidget.set(applicationContext, call.arguments as String)
                        result.success(null)
                    }
                    "tripAsk" -> {
                        if (Trip.allowed(this)) result.success(locationState())
                        else {
                            locationReply?.success("denied")
                            locationReply = result
                            requestPermissions(arrayOf(
                                Manifest.permission.ACCESS_FINE_LOCATION,
                                Manifest.permission.ACCESS_COARSE_LOCATION), ASK_LOCATION)
                        }
                    }
                    "tripStart" -> {
                        Trip.begin(applicationContext, call.arguments as String)
                        TripService.start(this)
                        result.success(null)
                    }
                    // Etter at telefonen har stoppet opptaket.
                    "tripAgain" -> {
                        // Android tillater det bare mens appen vises.
                        if (visible && !TripService.on && Trip.active(applicationContext) &&
                            Trip.allowed(this)) {
                            TripService.start(this)
                            Trip.add(applicationContext, "g,${System.currentTimeMillis()}")
                        }
                        result.success(null)
                    }
                    "tripPause" -> {
                        Trip.add(applicationContext,
                            "${if (call.arguments == true) "p" else "r"},${System.currentTimeMillis()}")
                        TripService.start(this)
                        result.success(null)
                    }
                    "tripRead" -> result.success(
                        Trip.read(applicationContext, call.arguments as Int))
                    "tripEnd" -> {
                        TripService.stop(this)
                        Trip.clear(applicationContext)
                        result.success(null)
                    }
                    "locationSettings" -> {
                        startActivity(if (Trip.allowed(this))
                            Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS)
                        else Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:$packageName")))
                        result.success(null)
                    }
                    "pinWidget" -> result.success(NextWidget.pin(applicationContext))
                    "pickFolder" -> pick(result, PICK_FOLDER,
                        // Den øverste mappen kan ikke velges, så start i Dokumenter.
                        Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).putExtra(
                            "android.provider.extra.INITIAL_URI",
                            android.provider.DocumentsContract.buildDocumentUri(
                                "com.android.externalstorage.documents", "primary:Documents")))
                    "pickFile" -> pick(result, PICK_FILE,
                        Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"))
                    "writeBackup" -> background(result) {
                        Backup.write(applicationContext,
                            Uri.parse(call.argument<String>("uri")),
                            call.argument<String>("name")!!, call.argument<String>("text")!!,
                            call.argument<Int>("keep")!!)
                        null
                    }
                    "restDone" -> {
                        if (visible) signal()
                        result.success(null)
                    }
                    "version" -> result.success(
                        packageManager.getPackageInfo(packageName, 0).versionName)
                    "cacheDir" -> result.success(cacheDir.path)
                    "canInstall" -> result.success(canInstall())
                    "askInstall" -> {
                        permissionReply?.success(false)
                        permissionReply = result
                        @Suppress("DEPRECATION")
                        startActivityForResult(
                            Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")), ASK_INSTALL)
                    }
                    "installApk" -> thread {
                        val error = runCatching {
                            InstallReceiver.install(applicationContext, File(call.arguments as String))
                        }.exceptionOrNull()
                        runOnUiThread {
                            if (error == null) result.success(null)
                            else result.error("install", error.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun signal() {
        val v = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        val pattern = longArrayOf(0, 250, 150, 250)
        if (Build.VERSION.SDK_INT >= 26) v.vibrate(VibrationEffect.createWaveform(pattern, -1))
        else v.vibrate(pattern, -1)
        try {
            val tone = ToneGenerator(AudioManager.STREAM_MUSIC, 90)
            tone.startTone(ToneGenerator.TONE_PROP_BEEP2, 500)
            Handler(Looper.getMainLooper()).postDelayed({ tone.release() }, 800)
        } catch (_: RuntimeException) {
            // Lydutgangen er opptatt; vibrasjonen holder.
        }
    }
}
