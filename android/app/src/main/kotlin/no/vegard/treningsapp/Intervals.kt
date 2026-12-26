package no.vegard.treningsapp

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import org.json.JSONArray

/** Lyd og varsler for intervallklokka. */
object Intervals {
    const val ID = 2
    private const val FIRST = 400
    private const val MAX = 70 // 30 drag med pauser gir 61

    private fun raw(sound: String) = when (sound) {
        "work" -> R.raw.int_work
        "rest" -> R.raw.int_rest
        "done" -> R.raw.int_done
        else -> R.raw.int_tick
    }

    private fun pattern(sound: String) = when (sound) {
        "work" -> longArrayOf(0, 180, 70, 180, 70, 480)
        "rest" -> longArrayOf(0, 700)
        else -> longArrayOf(0, 200, 100, 200, 100, 600)
    }

    private fun pending(context: Context, code: Int, fill: Intent.() -> Unit = {}) =
        PendingIntent.getBroadcast(
            context, code, Intent(context, IntervalReceiver::class.java).apply(fill),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    fun open(context: Context): PendingIntent = PendingIntent.getActivity(
        context, ID,
        context.packageManager.getLaunchIntentForPackage(context.packageName)!!
            .putExtra("open", "intervall"),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    /** Erstatter alle bytter. [json] er en liste med at, sound, title og text. */
    fun set(context: Context, json: String) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        for (i in 0 until MAX) alarms.cancel(pending(context, FIRST + i))
        val list = JSONArray(json)
        for (i in 0 until minOf(list.length(), MAX)) {
            val r = list.getJSONObject(i)
            val at = r.getLong("at")
            val intent = pending(context, FIRST + i) {
                for (k in listOf("sound", "title", "text")) putExtra(k, r.getString(k))
            }
            // Vekkerklokke er det eneste som kommer på sekundet når skjermen er av.
            if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms())
                alarms.setAlarmClock(AlarmManager.AlarmClockInfo(at, open(context)), intent)
            else alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
        }
    }

    /** Spiller lyden mens appen vises. Musikk dempes så lenge. */
    @Suppress("DEPRECATION")
    fun play(context: Context, sound: String) {
        if (sound != "tick") {
            val v = context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            if (Build.VERSION.SDK_INT >= 26)
                v.vibrate(VibrationEffect.createWaveform(pattern(sound), -1))
            else v.vibrate(pattern(sound), -1)
        }
        val audio = context.getSystemService(AudioManager::class.java)
        val media = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
        val player = MediaPlayer.create(context, raw(sound), media,
            audio.generateAudioSessionId()) ?: return
        val focus = if (Build.VERSION.SDK_INT >= 26)
            AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                .setAudioAttributes(media).build() else null
        if (focus != null && Build.VERSION.SDK_INT >= 26) audio.requestAudioFocus(focus)
        player.setOnCompletionListener {
            it.release()
            if (focus != null && Build.VERSION.SDK_INT >= 26) audio.abandonAudioFocusRequest(focus)
        }
        player.start()
    }

    @Suppress("DEPRECATION")
    fun notify(context: Context, sound: String, title: String, text: String) {
        val nm = context.getSystemService(NotificationManager::class.java)
        // Med navnet, for nummeret kan bli et annet i neste versjon av appen,
        // og kanalen beholder adressen den ble laget med.
        val file = context.resources.getResourceEntryName(raw(sound))
        val uri = Uri.parse("android.resource://${context.packageName}/raw/$file")
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            // Lyden hører til kanalen, så hver lyd har sin egen.
            val name = when (sound) {
                "work" -> "Intervaller: arbeid"
                "rest" -> "Intervaller: pause"
                else -> "Intervaller: ferdig"
            }
            nm.createNotificationChannel(NotificationChannel(
                "intervall_$sound", name, NotificationManager.IMPORTANCE_HIGH).apply {
                setSound(uri, AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
                enableVibration(true)
                vibrationPattern = pattern(sound)
            })
            Notification.Builder(context, "intervall_$sound")
        } else Notification.Builder(context).setSound(uri).setVibrate(pattern(sound))
            .setPriority(Notification.PRIORITY_HIGH)
        nm.notify(ID, builder
            .setSmallIcon(R.drawable.ic_stat)
            .setContentTitle(title)
            .setContentText(text)
            .setContentIntent(open(context))
            .setAutoCancel(true)
            .build())
    }
}

/** Et bytte mellom arbeid og pause mens appen ikke vises. */
class IntervalReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (MainActivity.visible) return
        Intervals.notify(context, intent.getStringExtra("sound") ?: return,
            intent.getStringExtra("title") ?: return, intent.getStringExtra("text") ?: "")
    }
}
