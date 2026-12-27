package com.example.agenda_reza.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.widget.RemoteViews
import com.example.agenda_reza.MainActivity
import com.example.agenda_reza.R

class ReZyDayDailyWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.notifyAppWidgetViewDataChanged(id, R.id.daily_list)
            updateWidget(context, appWidgetManager, id)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH) {
            ReZyDayWidgetUpdater.updateAll(context)
        }
    }

    companion object {
        private const val ACTION_REFRESH = "com.example.agenda_reza.DAILY_WIDGET_REFRESH"

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val palette = WidgetDataStore.palette(context)
            val todayEvents = WidgetDataStore.getTodayEvents(context)
            val views = RemoteViews(context.packageName, R.layout.widget_daily)

            views.setInt(R.id.widget_root, "setBackgroundResource", palette.bgRes)
            views.setTextViewText(R.id.daily_date_label, WidgetDataStore.todayBannerLabel())
            views.setTextColor(R.id.daily_date_label, palette.accent)
            views.setTextColor(R.id.daily_title, palette.ink)
            views.setTextColor(R.id.daily_empty, palette.inkMuted)

            views.setTextViewText(R.id.daily_count_badge, "${todayEvents.size}")
            views.setInt(R.id.daily_count_badge, "setBackgroundResource", palette.softBgRes)
            views.setTextColor(R.id.daily_count_badge, palette.accent)

            views.setInt(R.id.daily_btn_refresh, "setColorFilter", palette.inkMuted)
            views.setInt(R.id.daily_btn_add, "setBackgroundResource", palette.pillBgRes)
            views.setInt(R.id.daily_btn_add, "setColorFilter", Color.WHITE)

            // RemoteViewsService adapter
            val serviceIntent = Intent(context, ReZyDayDailyRemoteViewsService::class.java).apply {
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                data = Uri.parse(toUri(Intent.URI_INTENT_SCHEME))
            }
            views.setRemoteAdapter(R.id.daily_list, serviceIntent)
            views.setEmptyView(R.id.daily_list, R.id.daily_empty)

            // Template click for items -> open ReZyDay on today
            val itemClickIntent = Intent(context, MainActivity::class.java).apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                )
            }
            val itemClickPi = PendingIntent.getActivity(
                context,
                6000 + appWidgetId,
                itemClickIntent,
                ReZyDayWidgetUpdater.mutableFlags(),
            )
            views.setPendingIntentTemplate(R.id.daily_list, itemClickPi)

            // Header clicks
            views.setOnClickPendingIntent(
                R.id.daily_header_wrap,
                ReZyDayWidgetUpdater.openAppPendingIntent(
                    context,
                    6100 + appWidgetId,
                    openDateKey = WidgetDataStore.todayDateKey(),
                ),
            )
            views.setOnClickPendingIntent(
                R.id.daily_btn_add,
                ReZyDayWidgetUpdater.openAppPendingIntent(
                    context,
                    6200 + appWidgetId,
                    openDateKey = WidgetDataStore.todayDateKey(),
                    quickAddType = "event",
                ),
            )
            val refreshIntent = Intent(context, ReZyDayDailyWidgetProvider::class.java).apply {
                action = ACTION_REFRESH
            }
            views.setOnClickPendingIntent(
                R.id.daily_btn_refresh,
                PendingIntent.getBroadcast(
                    context,
                    6300 + appWidgetId,
                    refreshIntent,
                    ReZyDayWidgetUpdater.immutableFlags(),
                ),
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
