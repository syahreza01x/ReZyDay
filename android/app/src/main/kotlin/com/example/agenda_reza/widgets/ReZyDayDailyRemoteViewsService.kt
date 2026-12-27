package com.example.agenda_reza.widgets

import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import com.example.agenda_reza.R

class ReZyDayDailyRemoteViewsService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        return DailyRemoteViewsFactory(applicationContext)
    }
}

private class DailyRemoteViewsFactory(
    private val context: Context,
) : RemoteViewsService.RemoteViewsFactory {

    private var items: List<WidgetEventRow> = emptyList()
    private var palette: WidgetPalette = WidgetDataStore.palette(context)

    override fun onCreate() {}

    override fun onDataSetChanged() {
        palette = WidgetDataStore.palette(context)
        items = WidgetDataStore.getTodayEvents(context)
    }

    override fun onDestroy() {
        items = emptyList()
    }

    override fun getCount(): Int = items.size

    override fun getViewAt(position: Int): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_daily_item)
        if (position < 0 || position >= items.size) return views

        val item = items[position]
        views.setInt(R.id.daily_item_root, "setBackgroundResource", palette.itemBgRes)
        views.setInt(R.id.daily_item_bar, "setColorFilter", item.colorValue)
        views.setTextViewText(R.id.daily_item_time, item.formattedTime())
        views.setTextColor(R.id.daily_item_time, item.colorValue)
        views.setTextViewText(R.id.daily_item_title, item.title)
        views.setTextColor(R.id.daily_item_title, palette.ink)

        if (item.location.isNotBlank()) {
            views.setViewVisibility(R.id.daily_item_location, View.VISIBLE)
            views.setTextViewText(R.id.daily_item_location, item.location)
            views.setTextColor(R.id.daily_item_location, palette.inkMuted)
        } else {
            views.setViewVisibility(R.id.daily_item_location, View.GONE)
        }

        val fillIn = Intent().apply {
            putExtra(ReZyDayWidgetUpdater.EXTRA_OPEN_DATE, WidgetDataStore.todayDateKey())
        }
        views.setOnClickFillInIntent(R.id.daily_item_root, fillIn)
        return views
    }

    override fun getLoadingView(): RemoteViews? = null
    override fun getViewTypeCount(): Int = 1
    override fun getItemId(position: Int): Long = position.toLong()
    override fun hasStableIds(): Boolean = false
}
