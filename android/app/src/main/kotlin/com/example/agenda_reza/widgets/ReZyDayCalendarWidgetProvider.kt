package com.example.agenda_reza.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import com.example.agenda_reza.R
import java.util.Calendar

class ReZyDayCalendarWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (id in appWidgetIds) {
            updateWidget(context, appWidgetManager, id)
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        val editor = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
        for (id in appWidgetIds) {
            editor.remove(offsetKey(id))
        }
        editor.apply()
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action ?: return
        val appWidgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val currentOffset = prefs.getInt(offsetKey(appWidgetId), 0)

        when (action) {
            ACTION_PREV_MONTH -> {
                prefs.edit().putInt(offsetKey(appWidgetId), currentOffset - 1).apply()
                updateWidget(context, AppWidgetManager.getInstance(context), appWidgetId)
            }
            ACTION_NEXT_MONTH -> {
                prefs.edit().putInt(offsetKey(appWidgetId), currentOffset + 1).apply()
                updateWidget(context, AppWidgetManager.getInstance(context), appWidgetId)
            }
            ACTION_RESET_TODAY -> {
                prefs.edit().putInt(offsetKey(appWidgetId), 0).apply()
                updateWidget(context, AppWidgetManager.getInstance(context), appWidgetId)
            }
        }
    }

    companion object {
        private const val PREFS_NAME = "rezyday_cal_widget_prefs"
        private const val ACTION_PREV_MONTH = "com.example.agenda_reza.CAL_PREV_MONTH"
        private const val ACTION_NEXT_MONTH = "com.example.agenda_reza.CAL_NEXT_MONTH"
        private const val ACTION_RESET_TODAY = "com.example.agenda_reza.CAL_RESET_TODAY"

        private val rowIds = intArrayOf(
            R.id.cal_row_0,
            R.id.cal_row_1,
            R.id.cal_row_2,
            R.id.cal_row_3,
            R.id.cal_row_4,
            R.id.cal_row_5,
        )
        private val weekdayIds = intArrayOf(
            R.id.cal_wd_0,
            R.id.cal_wd_1,
            R.id.cal_wd_2,
            R.id.cal_wd_3,
            R.id.cal_wd_4,
            R.id.cal_wd_5,
            R.id.cal_wd_6,
        )

        private fun offsetKey(appWidgetId: Int) = "month_offset_$appWidgetId"

        fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val palette = WidgetDataStore.palette(context)
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val monthOffset = prefs.getInt(offsetKey(appWidgetId), 0)

            val todayCal = Calendar.getInstance()
            val todayYear = todayCal.get(Calendar.YEAR)
            val todayMonth = todayCal.get(Calendar.MONTH)
            val todayDay = todayCal.get(Calendar.DAY_OF_MONTH)

            val displayCal = Calendar.getInstance().apply {
                set(Calendar.DAY_OF_MONTH, 1)
                add(Calendar.MONTH, monthOffset)
            }
            val year = displayCal.get(Calendar.YEAR)
            val month0 = displayCal.get(Calendar.MONTH)
            val daysInMonth = displayCal.getActualMaximum(Calendar.DAY_OF_MONTH)

            // Convert Calendar.DAY_OF_WEEK (Sun=1..Sat=7) -> Mon=0..Sun=6
            val firstDow = displayCal.get(Calendar.DAY_OF_WEEK)
            val leadingBlanks = (firstDow + 5) % 7

            val indicators = WidgetDataStore.getMonthIndicators(context, year, month0)

            val views = RemoteViews(context.packageName, R.layout.widget_calendar)
            views.setInt(R.id.widget_root, "setBackgroundResource", palette.bgRes)
            views.setTextViewText(R.id.cal_month_title, WidgetDataStore.monthYearLabel(year, month0))
            views.setTextColor(R.id.cal_month_title, palette.ink)
            views.setTextColor(R.id.cal_brand_badge, palette.accent)

            views.setInt(R.id.cal_btn_prev, "setColorFilter", palette.ink)
            views.setInt(R.id.cal_btn_next, "setColorFilter", palette.ink)
            views.setInt(R.id.cal_btn_today, "setBackgroundResource", palette.softBgRes)
            views.setTextColor(R.id.cal_btn_today, palette.accent)
            views.setInt(R.id.cal_btn_add, "setBackgroundResource", palette.pillBgRes)
            views.setInt(R.id.cal_btn_add, "setColorFilter", Color.WHITE)

            for (i in 0..6) {
                views.setTextColor(weekdayIds[i], if (i >= 5) palette.danger else palette.inkMuted)
            }

            // Header button actions
            views.setOnClickPendingIntent(
                R.id.cal_header_title_wrap,
                ReZyDayWidgetUpdater.openAppPendingIntent(context, 4000 + appWidgetId),
            )
            views.setOnClickPendingIntent(
                R.id.cal_btn_prev,
                actionPendingIntent(context, appWidgetId, ACTION_PREV_MONTH, 4100 + appWidgetId),
            )
            views.setOnClickPendingIntent(
                R.id.cal_btn_next,
                actionPendingIntent(context, appWidgetId, ACTION_NEXT_MONTH, 4200 + appWidgetId),
            )
            views.setOnClickPendingIntent(
                R.id.cal_btn_today,
                actionPendingIntent(context, appWidgetId, ACTION_RESET_TODAY, 4300 + appWidgetId),
            )
            views.setOnClickPendingIntent(
                R.id.cal_btn_add,
                ReZyDayWidgetUpdater.openAppPendingIntent(
                    context,
                    4400 + appWidgetId,
                    quickAddType = "event",
                ),
            )

            val prevCal = (displayCal.clone() as Calendar).apply { add(Calendar.MONTH, -1) }
            val prevYear = prevCal.get(Calendar.YEAR)
            val prevMonth0 = prevCal.get(Calendar.MONTH)
            val daysInPrevMonth = prevCal.getActualMaximum(Calendar.DAY_OF_MONTH)

            val nextCal = (displayCal.clone() as Calendar).apply { add(Calendar.MONTH, 1) }
            val nextYear = nextCal.get(Calendar.YEAR)
            val nextMonth0 = nextCal.get(Calendar.MONTH)

            val outOfMonthTextColor = (palette.inkMuted and 0x00FFFFFF) or 0x66000000

            // Populate only the week rows actually needed (4, 5, or 6) and fill
            // leading/trailing days in muted ink so the grid forms a full symmetric rectangle.
            val rowsNeeded = (leadingBlanks + daysInMonth + 6) / 7
            for (row in 0 until 6) {
                val rowId = rowIds[row]
                views.removeAllViews(rowId)
                if (row >= rowsNeeded) {
                    views.setViewVisibility(rowId, View.GONE)
                    continue
                }
                views.setViewVisibility(rowId, View.VISIBLE)
                for (col in 0 until 7) {
                    val cellIdx = row * 7 + col
                    val dayNum = cellIdx - leadingBlanks + 1
                    val cell = RemoteViews(context.packageName, R.layout.widget_calendar_cell)

                    if (dayNum < 1 || dayNum > daysInMonth) {
                        val otherYear: Int
                        val otherMonth0: Int
                        val otherDay: Int
                        if (dayNum < 1) {
                            otherYear = prevYear
                            otherMonth0 = prevMonth0
                            otherDay = daysInPrevMonth + dayNum
                        } else {
                            otherYear = nextYear
                            otherMonth0 = nextMonth0
                            otherDay = dayNum - daysInMonth
                        }
                        cell.setInt(R.id.cal_cell_root, "setBackgroundResource", palette.cellBgRes)
                        cell.setInt(R.id.cal_cell_day, "setBackgroundResource", 0)
                        cell.setTextViewText(R.id.cal_cell_day, otherDay.toString())
                        cell.setTextColor(R.id.cal_cell_day, outOfMonthTextColor)
                        cell.setViewVisibility(R.id.cal_cell_dot_event, View.GONE)
                        cell.setViewVisibility(R.id.cal_cell_dot_task, View.GONE)

                        val dateKey = WidgetDataStore.dateKeyOf(otherYear, otherMonth0 + 1, otherDay)
                        cell.setOnClickPendingIntent(
                            R.id.cal_cell_root,
                            ReZyDayWidgetUpdater.openAppPendingIntent(
                                context,
                                5000 + appWidgetId * 50 + cellIdx,
                                openDateKey = dateKey,
                            ),
                        )
                    } else {
                        val isToday = (year == todayYear && month0 == todayMonth && dayNum == todayDay)
                        val isWeekend = col >= 5
                        cell.setInt(
                            R.id.cal_cell_root,
                            "setBackgroundResource",
                            if (isToday) palette.pillBgRes else palette.cellBgRes,
                        )
                        cell.setTextViewText(R.id.cal_cell_day, dayNum.toString())
                        cell.setTextColor(
                            R.id.cal_cell_day,
                            when {
                                isToday -> Color.WHITE
                                isWeekend -> palette.danger
                                else -> palette.ink
                            },
                        )

                        val eventColor = indicators.eventColorByDay[dayNum]
                        if (eventColor != null) {
                            cell.setViewVisibility(R.id.cal_cell_dot_event, View.VISIBLE)
                            cell.setInt(
                                R.id.cal_cell_dot_event,
                                "setColorFilter",
                                if (isToday) Color.WHITE else eventColor,
                            )
                        } else {
                            cell.setViewVisibility(R.id.cal_cell_dot_event, View.GONE)
                        }

                        if (indicators.taskDays.contains(dayNum)) {
                            cell.setViewVisibility(R.id.cal_cell_dot_task, View.VISIBLE)
                            cell.setInt(
                                R.id.cal_cell_dot_task,
                                "setColorFilter",
                                if (isToday) Color.WHITE else palette.positive,
                            )
                        } else {
                            cell.setViewVisibility(R.id.cal_cell_dot_task, View.GONE)
                        }

                        val dateKey = WidgetDataStore.dateKeyOf(year, month0 + 1, dayNum)
                        cell.setOnClickPendingIntent(
                            R.id.cal_cell_root,
                            ReZyDayWidgetUpdater.openAppPendingIntent(
                                context,
                                5000 + appWidgetId * 50 + dayNum,
                                openDateKey = dateKey,
                            ),
                        )
                    }

                    views.addView(rowId, cell)
                }
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun actionPendingIntent(
            context: Context,
            appWidgetId: Int,
            action: String,
            requestCode: Int,
        ): PendingIntent {
            val intent = Intent(context, ReZyDayCalendarWidgetProvider::class.java).apply {
                this.action = action
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            }
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                ReZyDayWidgetUpdater.immutableFlags(),
            )
        }
    }
}
