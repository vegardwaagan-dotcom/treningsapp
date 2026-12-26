package no.vegard.treningsapp

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/** Varsler at hvilen er over når appen ikke er framme. */
class RestReceiver : BroadcastReceiver() {
    companion object { const val ID = 1 }

    @Suppress("DEPRECATION")
    override fun onReceive(context: Context, intent: Intent) {
        if (MainActivity.visible) return
        val nm = context.getSystemService(NotificationManager::class.java)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            val ch = NotificationChannel("hvile", "Hviletimer", NotificationManager.IMPORTANCE_HIGH)
            ch.enableVibration(true)
            nm.createNotificationChannel(ch)
            Notification.Builder(context, "hvile")
        } else Notification.Builder(context).setDefaults(Notification.DEFAULT_ALL)
            .setPriority(Notification.PRIORITY_HIGH)
        val open = PendingIntent.getActivity(
            context, 0,
            context.packageManager.getLaunchIntentForPackage(context.packageName),
            PendingIntent.FLAG_IMMUTABLE)
        nm.notify(ID, builder
            .setSmallIcon(R.drawable.ic_stat)
            .setContentTitle("Hvilen er over")
            .setContentText("Klar for neste sett")
            .setContentIntent(open)
            .setAutoCancel(true)
            .build())
    }
}
