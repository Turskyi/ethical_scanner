package com.turskyi.ethical_scanner

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import java.util.Calendar

class ScanWidget : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId, widgetData)
        }
    }
}

internal fun updateAppWidget(
    context: Context,
    appWidgetManager: AppWidgetManager,
    appWidgetId: Int,
    widgetData: SharedPreferences = HomeWidgetPlugin.getData(context),
) {
    val views = RemoteViews(context.packageName, R.layout.scan_widget)

    val savedLang = widgetData.getString("selected_language", null)
        ?: widgetData.getString("flutter.selected_language", null)
        ?: if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            context.resources.configuration.locales.get(0).language
        } else {
            @Suppress("DEPRECATION")
            context.resources.configuration.locale.language
        }

    val isUkrainian = savedLang?.startsWith("uk") == true

    val scanText = if (isUkrainian) "Сканувати" else "Scan"
    val contentDescription = if (isUkrainian) "Сканувати продукт" else "Scan a product"

    views.setTextViewText(R.id.text_scan, scanText)
    views.setContentDescription(R.id.image_scan, contentDescription)

    val month = Calendar.getInstance().get(Calendar.MONTH) + 1
    val seasonalSymbol = when (month) {
        12, 1, 2 -> "❄️"
        3, 4, 5 -> "🌸"
        6, 7, 8 -> "🦋"
        9, 10, 11 -> "🍁"
        else -> "🍁"
    }

    views.setTextViewText(R.id.text_seasonal_top, seasonalSymbol)
    views.setTextViewText(R.id.text_seasonal_bottom, seasonalSymbol)

    val intent = Intent(context, MainActivity::class.java).apply {
        action = "es.antonborri.home_widget.action.LAUNCH"
        data = Uri.parse("ethicalscanner://scan")
        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
    }

    val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    } else {
        PendingIntent.FLAG_UPDATE_CURRENT
    }

    val pendingIntent = PendingIntent.getActivity(context, 0, intent, flags)
    views.setOnClickPendingIntent(R.id.widget_container, pendingIntent)

    appWidgetManager.updateAppWidget(appWidgetId, views)
}
