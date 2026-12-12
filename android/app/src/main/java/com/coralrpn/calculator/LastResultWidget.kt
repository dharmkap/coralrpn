package com.coralrpn.calculator

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.text.format.DateUtils
import android.view.View
import android.widget.RemoteViews

/** iOS's Last Result widget (CoralWidget): the newest history result, its expression and when it was calculated. */
class LastResultWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = render(context, manager, ids)

    companion object {
        private const val PREFS = "last_result_widget"

        /** Records the newest result (if it changed) and redraws every widget. Called when the app leaves the screen. */
        fun publish(context: Context, item: HistoryItem?) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            if (item == null || item.id == prefs.getString("id", null)) return
            prefs.edit().putString("id", item.id).putString("result", item.result).putString("expression", item.expression)
                .putLong("at", System.currentTimeMillis()).apply()
            val manager = AppWidgetManager.getInstance(context)
            render(context, manager, manager.getAppWidgetIds(ComponentName(context, LastResultWidget::class.java)))
        }

        private fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            if (ids.isEmpty()) return
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.widget_last_result)
            val result = prefs.getString("result", null)
            if (result != null) {
                views.setTextViewText(R.id.widget_result, result)
                views.setTextViewText(R.id.widget_expression, prefs.getString("expression", ""))
                // An absolute time: a relative "5 min ago" would go stale between updates.
                views.setTextViewText(R.id.widget_time, DateUtils.formatDateTime(context, prefs.getLong("at", 0),
                    DateUtils.FORMAT_SHOW_TIME or DateUtils.FORMAT_SHOW_DATE or DateUtils.FORMAT_ABBREV_MONTH))
            } else {
                views.setViewVisibility(R.id.widget_expression, View.GONE)
                views.setViewVisibility(R.id.widget_time, View.GONE)
            }
            val open = PendingIntent.getActivity(context, 0, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
            views.setOnClickPendingIntent(R.id.widget_root, open)
            manager.updateAppWidget(ids, views)
        }
    }
}
