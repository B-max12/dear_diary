package com.yourname.deardiary

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

class InspirationWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val prompt = prefs.getString("flutter.widget_daily_prompt", "What are you grateful for today?")
            ?: "What are you grateful for today?"

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.inspiration_widget_layout)
            views.setTextViewText(R.id.widget_prompt_text, "\"$prompt\"")

            // Launch MainActivity when tapping Write button
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                0,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_write_btn, pendingIntent)
            views.setOnClickPendingIntent(R.id.widget_inspiration_root, pendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
