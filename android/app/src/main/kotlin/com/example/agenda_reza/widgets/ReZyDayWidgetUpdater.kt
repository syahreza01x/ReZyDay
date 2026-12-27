package com.example.agenda_reza.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import com.example.agenda_reza.MainActivity
import com.example.agenda_reza.R

object ReZyDayWidgetUpdater {
    const val EXTRA_OPEN_DATE = "extra_widget_open_date"
    const val EXTRA_QUICK_ADD_TYPE = "extra_widget_quick_add_type"

    fun immutableFlags(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
    }

    fun mutableFlags(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
    }

    fun openAppPendingIntent(
        context: Context,
        requestCode: Int,
        openDateKey: String? = null,
        quickAddType: String? = null,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = "com.example.agenda_reza.WIDGET_OPEN_$requestCode"
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
            if (openDateKey != null) {
                putExtra(EXTRA_OPEN_DATE, openDateKey)
            }
            if (quickAddType != null) {
                putExtra(EXTRA_QUICK_ADD_TYPE, quickAddType)
            }
        }
        return PendingIntent.getActivity(context, requestCode, intent, immutableFlags())
    }

    fun updateAll(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)

        val calIds = mgr.getAppWidgetIds(
            ComponentName(context, ReZyDayCalendarWidgetProvider::class.java),
        )
        for (id in calIds) {
            ReZyDayCalendarWidgetProvider.updateWidget(context, mgr, id)
        }

        val dailyIds = mgr.getAppWidgetIds(
            ComponentName(context, ReZyDayDailyWidgetProvider::class.java),
        )
        if (dailyIds.isNotEmpty()) {
            mgr.notifyAppWidgetViewDataChanged(dailyIds, R.id.daily_list)
            for (id in dailyIds) {
                ReZyDayDailyWidgetProvider.updateWidget(context, mgr, id)
            }
        }

        val todoIds = mgr.getAppWidgetIds(
            ComponentName(context, ReZyDayTodoWidgetProvider::class.java),
        )
        if (todoIds.isNotEmpty()) {
            mgr.notifyAppWidgetViewDataChanged(todoIds, R.id.todo_list)
            for (id in todoIds) {
                ReZyDayTodoWidgetProvider.updateWidget(context, mgr, id)
            }
        }
    }
}
