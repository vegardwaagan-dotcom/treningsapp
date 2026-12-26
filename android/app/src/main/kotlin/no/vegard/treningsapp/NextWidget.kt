package no.vegard.treningsapp

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.widget.RemoteViews
import org.json.JSONObject

/** Widget med neste økt. Appen legger inn teksten hver gang den endres. */
class NextWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, views(context))
    }

    companion object {
        private fun prefs(context: Context) =
            context.getSharedPreferences("widget", Context.MODE_PRIVATE)

        private fun name(context: Context) = ComponentName(context, NextWidget::class.java)

        /** [json] har title, text og button. */
        fun set(context: Context, json: String) {
            prefs(context).edit().putString("neste", json).apply()
            AppWidgetManager.getInstance(context)?.updateAppWidget(name(context), views(context))
        }

        private fun views(context: Context): RemoteViews {
            val j = JSONObject(prefs(context).getString("neste", null) ?: "{}")
            val open = PendingIntent.getActivity(
                context, 3,
                context.packageManager.getLaunchIntentForPackage(context.packageName)!!
                    .putExtra("open", "okt"),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            return RemoteViews(context.packageName, R.layout.next_widget).apply {
                setTextViewText(R.id.title, j.optString("title", "Treningsappen"))
                setTextViewText(R.id.text, j.optString("text", "Trykk for å åpne"))
                setTextViewText(R.id.button, j.optString("button", "Åpne"))
                setOnClickPendingIntent(R.id.root, open)
            }
        }

        /** Ber telefonen om å legge widgeten på hjemskjermen. */
        fun pin(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < 26) return false
            val m = AppWidgetManager.getInstance(context) ?: return false
            return m.isRequestPinAppWidgetSupported && m.requestPinAppWidget(name(context), null, null)
        }
    }
}
