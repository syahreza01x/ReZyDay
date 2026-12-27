package com.example.agenda_reza.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.widget.RemoteViews
import com.example.agenda_reza.R

class ReZyDayTodoWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.notifyAppWidgetViewDataChanged(id, R.id.todo_list)
            updateWidget(context, appWidgetManager, id)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_TOGGLE_TASK) {
            val taskId = intent.getStringExtra(EXTRA_TASK_ID) ?: return
            if (WidgetDataStore.toggleTaskCompleted(context, taskId)) {
                ReZyDayWidgetUpdater.updateAll(context)
            }
        }
    }

    companion object {
        const val ACTION_TOGGLE_TASK = "com.example.agenda_reza.TODO_WIDGET_TOGGLE"
        const val EXTRA_TASK_ID = "extra_todo_task_id"

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val palette = WidgetDataStore.palette(context)
            val tasks = WidgetDataStore.getWidgetTasks(context)
            val doneCount = tasks.count { it.isCompleted }

            val views = RemoteViews(context.packageName, R.layout.widget_todo)
            views.setInt(R.id.widget_root, "setBackgroundResource", palette.bgRes)
            views.setTextColor(R.id.todo_subtitle_label, palette.accent)
            views.setTextColor(R.id.todo_title, palette.ink)
            views.setTextColor(R.id.todo_empty, palette.inkMuted)

            views.setTextViewText(R.id.todo_progress_badge, "$doneCount/${tasks.size}")
            views.setInt(R.id.todo_progress_badge, "setBackgroundResource", palette.softBgRes)
            views.setTextColor(R.id.todo_progress_badge, palette.accent)

            views.setInt(R.id.todo_btn_add, "setBackgroundResource", palette.pillBgRes)
            views.setInt(R.id.todo_btn_add, "setColorFilter", Color.WHITE)

            // RemoteViewsService adapter
            val serviceIntent = Intent(context, ReZyDayTodoRemoteViewsService::class.java).apply {
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                data = Uri.parse(toUri(Intent.URI_INTENT_SCHEME))
            }
            views.setRemoteAdapter(R.id.todo_list, serviceIntent)
            views.setEmptyView(R.id.todo_list, R.id.todo_empty)

            // Interactive checkbox toggle broadcast template (explicit + FLAG_MUTABLE for API 31-36!)
            val toggleTemplate = Intent(context, ReZyDayTodoWidgetProvider::class.java).apply {
                action = ACTION_TOGGLE_TASK
            }
            val togglePi = PendingIntent.getBroadcast(
                context,
                7000 + appWidgetId,
                toggleTemplate,
                ReZyDayWidgetUpdater.mutableFlags(),
            )
            views.setPendingIntentTemplate(R.id.todo_list, togglePi)

            // Header clicks
            views.setOnClickPendingIntent(
                R.id.todo_header_wrap,
                ReZyDayWidgetUpdater.openAppPendingIntent(
                    context,
                    7100 + appWidgetId,
                    openDateKey = WidgetDataStore.todayDateKey(),
                ),
            )
            views.setOnClickPendingIntent(
                R.id.todo_btn_add,
                ReZyDayWidgetUpdater.openAppPendingIntent(
                    context,
                    7200 + appWidgetId,
                    openDateKey = WidgetDataStore.todayDateKey(),
                    quickAddType = "task",
                ),
            )

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
