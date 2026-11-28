package com.yourname.deardiary

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews

class StreakWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val streak = prefs.getLong("flutter.widget_streak_count", 0L).toInt()
        val tier = prefs.getString("flutter.widget_flame_tier", "spark") ?: "spark"

        val flameEmoji = when (tier) {
            "blaze" -> "🌟"
            "torch" -> "👑"
            "flame" -> "⚡"
            else -> "🔥"
        }

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.streak_widget_layout)
            views.setTextViewText(R.id.widget_streak_count, streak.toString())
            views.setTextViewText(R.id.widget_flame_emoji, flameEmoji)
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
