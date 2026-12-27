package com.example.agenda_reza.widgets

import android.content.Context
import android.content.Intent
import android.graphics.Paint
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import com.example.agenda_reza.R

class ReZyDayTodoRemoteViewsService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        return TodoRemoteViewsFactory(applicationContext)
    }
}

private class TodoRemoteViewsFactory(
    private val context: Context,
) : RemoteViewsService.RemoteViewsFactory {

    private var items: List<WidgetTaskRow> = emptyList()
    private var palette: WidgetPalette = WidgetDataStore.palette(context)

    override fun onCreate() {}

    override fun onDataSetChanged() {
        palette = WidgetDataStore.palette(context)
        items = WidgetDataStore.getWidgetTasks(context)
    }

    override fun onDestroy() {
        items = emptyList()
    }

    override fun getCount(): Int = items.size

    override fun getViewAt(position: Int): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_todo_item)
        if (position < 0 || position >= items.size) return views

        val item = items[position]
        views.setInt(R.id.todo_item_root, "setBackgroundResource", palette.itemBgRes)

        val circleColor = when {
            item.isCompleted -> palette.positive
            item.priority == "high" -> palette.danger
            item.priority == "medium" -> palette.accent
            else -> palette.inkMuted
        }
        views.setImageViewResource(
            R.id.todo_item_check,
            if (item.isCompleted) R.drawable.ic_widget_check_done else R.drawable.ic_widget_check_empty,
        )
        views.setInt(R.id.todo_item_check, "setColorFilter", circleColor)

        views.setTextViewText(R.id.todo_item_title, item.title)
        views.setTextColor(
            R.id.todo_item_title,
            if (item.isCompleted) palette.inkMuted else palette.ink,
        )
        views.setInt(
            R.id.todo_item_title,
            "setPaintFlags",
            if (item.isCompleted) {
                Paint.STRIKE_THRU_TEXT_FLAG or Paint.ANTI_ALIAS_FLAG
            } else {
                Paint.ANTI_ALIAS_FLAG
            },
        )

        val metaParts = mutableListOf<String>()
        if (item.isOverdue) metaParts.add("Terlambat")
        if (item.dueMinutes != null) metaParts.add(WidgetDataStore.formatMinutesHm(item.dueMinutes))
        if (item.priority == "high" && !item.isCompleted) metaParts.add("Penting")

        if (metaParts.isNotEmpty()) {
            views.setViewVisibility(R.id.todo_item_meta, View.VISIBLE)
            views.setTextViewText(R.id.todo_item_meta, metaParts.joinToString(" · "))
            views.setTextColor(
                R.id.todo_item_meta,
                if (item.isOverdue) palette.danger else palette.inkMuted,
            )
        } else {
            views.setViewVisibility(R.id.todo_item_meta, View.GONE)
        }

        val fillIn = Intent().apply {
            putExtra(ReZyDayTodoWidgetProvider.EXTRA_TASK_ID, item.id)
        }
        views.setOnClickFillInIntent(R.id.todo_item_root, fillIn)
        return views
    }

    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount(): Int = 1
    override fun getItemId(position: Int): Long = position.toLong()
    override fun hasStableIds(): Boolean = false
}
