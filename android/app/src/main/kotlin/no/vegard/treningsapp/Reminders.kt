package no.vegard.treningsapp

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray

/**
 * Påminnelser fram i tid. Lista lagres, fordi Android glemmer alarmer når
 * telefonen starter på nytt.
 */
object Reminders {
    private const val FIRST = 100
    private const val MAX = 200 // en uke faste med påminnelse hver time gir 113

    private fun prefs(context: Context) =
        context.getSharedPreferences("paaminnelser", Context.MODE_PRIVATE)

    private fun pending(context: Context, code: Int, fill: Intent.() -> Unit = {}) =
        PendingIntent.getBroadcast(
            context, code, Intent(context, ReminderReceiver::class.java).apply(fill),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    /** Erstatter alle påminnelser. [json] er en liste med at, id, title, text,
     *  og eventuelt channel (kanalens navn) og open (siden som skal åpnes). */
    fun set(context: Context, json: String) {
        prefs(context).edit().putString("liste", json).apply()
        schedule(context)
    }

    fun schedule(context: Context) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        for (i in 0 until MAX) alarms.cancel(pending(context, FIRST + i))
        val list = JSONArray(prefs(context).getString("liste", "[]"))
        val now = System.currentTimeMillis()
        for (i in 0 until minOf(list.length(), MAX)) {
            val r = list.getJSONObject(i)
            val at = r.getLong("at")
            if (at <= now) continue
            val intent = pending(context, FIRST + i) {
                putExtra("id", r.getInt("id"))
                putExtra("title", r.getString("title"))
                putExtra("text", r.getString("text"))
                for (k in listOf("channel", "open")) if (r.has(k)) putExtra(k, r.getString(k))
            }
            if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms())
                alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
            else alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
        }
    }
}

class ReminderReceiver : BroadcastReceiver() {
    @Suppress("DEPRECATION")
    override fun onReceive(context: Context, intent: Intent) {
        val title = intent.getStringExtra("title") ?: return
        val text = intent.getStringExtra("text")
        val id = intent.getIntExtra("id", 10)
        val nm = context.getSystemService(NotificationManager::class.java)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            val name = intent.getStringExtra("channel") ?: "Faste"
            nm.createNotificationChannel(NotificationChannel(
                name.lowercase(), name, NotificationManager.IMPORTANCE_HIGH))
            Notification.Builder(context, name.lowercase())
        } else Notification.Builder(context).setDefaults(Notification.DEFAULT_ALL)
            .setPriority(Notification.PRIORITY_HIGH)
        val open = PendingIntent.getActivity(
            context, id,
            context.packageManager.getLaunchIntentForPackage(context.packageName)!!
                .putExtra("open", intent.getStringExtra("open")),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        nm.notify(id, builder
            .setSmallIcon(R.drawable.ic_stat)
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setContentIntent(open)
            .setAutoCancel(true)
            .build())
    }
}

/** Setter alarmene på nytt etter omstart og oppdatering av appen. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) Reminders.schedule(context)
    }
}
