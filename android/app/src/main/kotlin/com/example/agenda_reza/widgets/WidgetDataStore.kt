package com.example.agenda_reza.widgets

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase
import com.example.agenda_reza.R
import java.util.Calendar
import java.util.Locale

data class WidgetPalette(
    val isDark: Boolean,
    val bgRes: Int,
    val itemBgRes: Int,
    val cellBgRes: Int,
    val pillBgRes: Int,
    val softBgRes: Int,
    val ink: Int,
    val inkMuted: Int,
    val accent: Int,
    val positive: Int,
    val danger: Int,
    val warning: Int,
)

data class WidgetEventRow(
    val id: String,
    val title: String,
    val location: String,
    val startAtMs: Long,
    val endAtMs: Long,
    val isAllDay: Boolean,
    val colorValue: Int,
) {
    fun formattedTime(): String {
        if (isAllDay) return "Seharian"
        return "${WidgetDataStore.formatHm(startAtMs)} – ${WidgetDataStore.formatHm(endAtMs)}"
    }
}

data class WidgetTaskRow(
    val id: String,
    val title: String,
    val dueDateKey: String?,
    val dueMinutes: Int?,
    val priority: String,
    val isCompleted: Boolean,
    val isOverdue: Boolean,
)

data class MonthIndicators(
    val eventColorByDay: Map<Int, Int>,
    val taskDays: Set<Int>,
)

object WidgetDataStore {
    private const val DB_NAME = "rezyday_agenda.db"
    private const val FLUTTER_PREFS = "FlutterSharedPreferences"
    private const val THEME_KEY = "flutter.rezyday_theme_preset"

    private val monthsFull = arrayOf(
        "Januari", "Februari", "Maret", "April", "Mei", "Juni",
        "Juli", "Agustus", "September", "Oktober", "November", "Desember",
    )
    private val monthsShort = arrayOf(
        "JAN", "FEB", "MAR", "APR", "MEI", "JUN",
        "JUL", "AGU", "SEP", "OKT", "NOV", "DES",
    )
    private val weekdaysShort = arrayOf(
        "MIN", "SEN", "SEL", "RAB", "KAM", "JUM", "SAB",
    )

    fun isDarkTheme(context: Context): Boolean {
        val prefs = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
        return prefs.getString(THEME_KEY, "tatsumi") == "shibuya"
    }

    fun palette(context: Context): WidgetPalette {
        return if (isDarkTheme(context)) {
            WidgetPalette(
                isDark = true,
                bgRes = R.drawable.bg_widget_p5r,
                itemBgRes = R.drawable.bg_widget_item_p5r,
                cellBgRes = R.drawable.bg_widget_cell_p5r,
                pillBgRes = R.drawable.bg_widget_pill_p5r,
                softBgRes = R.drawable.bg_widget_soft_p5r,
                ink = 0xFFF5F3EE.toInt(),
                inkMuted = 0xFFB5B1C0.toInt(),
                accent = 0xFFE62434.toInt(),
                positive = 0xFF34D399.toInt(),
                danger = 0xFFFF5A67.toInt(),
                warning = 0xFFFBBF24.toInt(),
            )
        } else {
            WidgetPalette(
                isDark = false,
                bgRes = R.drawable.bg_widget_p3r,
                itemBgRes = R.drawable.bg_widget_item_p3r,
                cellBgRes = R.drawable.bg_widget_cell_p3r,
                pillBgRes = R.drawable.bg_widget_pill_p3r,
                softBgRes = R.drawable.bg_widget_soft_p3r,
                ink = 0xFF0F1D3A.toInt(),
                inkMuted = 0xFF475776.toInt(),
                accent = 0xFF1565F0.toInt(),
                positive = 0xFF157A57.toInt(),
                danger = 0xFFC93B3B.toInt(),
                warning = 0xFFB45309.toInt(),
            )
        }
    }

    fun monthYearLabel(year: Int, month0: Int): String =
        "${monthsFull[month0.coerceIn(0, 11)]} $year"

    fun todayBannerLabel(): String {
        val cal = Calendar.getInstance()
        val wd = weekdaysShort[(cal.get(Calendar.DAY_OF_WEEK) - 1).coerceIn(0, 6)]
        val day = cal.get(Calendar.DAY_OF_MONTH)
        val mon = monthsShort[cal.get(Calendar.MONTH).coerceIn(0, 11)]
        return "HARI INI · $wd, $day $mon"
    }

    fun todayDateKey(): String {
        val cal = Calendar.getInstance()
        return dateKeyOf(
            cal.get(Calendar.YEAR),
            cal.get(Calendar.MONTH) + 1,
            cal.get(Calendar.DAY_OF_MONTH),
        )
    }

    fun dateKeyOf(year: Int, month1To12: Int, day: Int): String =
        String.format(Locale.US, "%04d-%02d-%02d", year, month1To12, day)

    fun formatHm(ms: Long): String {
        val cal = Calendar.getInstance().apply { timeInMillis = ms }
        return String.format(
            Locale.US,
            "%02d:%02d",
            cal.get(Calendar.HOUR_OF_DAY),
            cal.get(Calendar.MINUTE),
        )
    }

    fun formatMinutesHm(minutes: Int): String {
        val clamped = minutes.coerceIn(0, 23 * 60 + 59)
        return String.format(Locale.US, "%02d:%02d", clamped / 60, clamped % 60)
    }

    private fun openDb(context: Context, writable: Boolean = false): SQLiteDatabase? {
        val file = context.getDatabasePath(DB_NAME)
        if (!file.exists()) return null
        return try {
            val flags = if (writable) SQLiteDatabase.OPEN_READWRITE else SQLiteDatabase.OPEN_READONLY
            SQLiteDatabase.openDatabase(file.path, null, flags)
        } catch (_: Exception) {
            null
        }
    }

    private fun loadHiddenCalendarIds(db: SQLiteDatabase): Set<String> {
        val hidden = mutableSetOf<String>()
        try {
            db.rawQuery("SELECT id FROM calendars WHERE is_visible = 0", null).use { c ->
                while (c.moveToNext()) {
                    hidden.add(c.getString(0))
                }
            }
        } catch (_: Exception) {
        }
        return hidden
    }

    fun getTodayEvents(context: Context): List<WidgetEventRow> {
        val db = openDb(context) ?: return emptyList()
        val result = mutableListOf<WidgetEventRow>()
        try {
            val hidden = loadHiddenCalendarIds(db)
            val startCal = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            val dayStart = startCal.timeInMillis
            val dayEnd = dayStart + 86_400_000L

            db.rawQuery(
                """
                SELECT id, calendar_id, title, location, start_at, end_at, is_all_day, color_value
                FROM events
                WHERE sync_status != 'pendingDelete'
                  AND start_at < ?
                  AND (end_at > ? OR (end_at = start_at AND start_at >= ?))
                ORDER BY is_all_day DESC, start_at ASC
                """.trimIndent(),
                arrayOf(dayEnd.toString(), dayStart.toString(), dayStart.toString()),
            ).use { c ->
                while (c.moveToNext()) {
                    val calId = c.getString(1) ?: ""
                    if (hidden.contains(calId)) continue
                    val startMs = c.getLong(4)
                    val endMs = c.getLong(5)
                    val allDay = c.getInt(6) == 1
                    result.add(
                        WidgetEventRow(
                            id = c.getString(0),
                            title = c.getString(2) ?: "(Tanpa judul)",
                            location = c.getString(3) ?: "",
                            startAtMs = startMs,
                            endAtMs = endMs,
                            isAllDay = allDay,
                            colorValue = c.getInt(7),
                        ),
                    )
                }
            }
        } catch (_: Exception) {
        } finally {
            db.close()
        }
        return result
    }

    fun getMonthIndicators(context: Context, year: Int, month0: Int): MonthIndicators {
        val db = openDb(context) ?: return MonthIndicators(emptyMap(), emptySet())
        val eventColorByDay = mutableMapOf<Int, Int>()
        val taskDays = mutableSetOf<Int>()
        try {
            val hidden = loadHiddenCalendarIds(db)
            val cal = Calendar.getInstance().apply {
                set(year, month0, 1, 0, 0, 0)
                set(Calendar.MILLISECOND, 0)
            }
            val daysInMonth = cal.getActualMaximum(Calendar.DAY_OF_MONTH)
            val monthStartMs = cal.timeInMillis
            cal.add(Calendar.MONTH, 1)
            val monthEndMs = cal.timeInMillis

            db.rawQuery(
                """
                SELECT calendar_id, start_at, end_at, is_all_day, color_value
                FROM events
                WHERE sync_status != 'pendingDelete'
                  AND start_at < ?
                  AND end_at >= ?
                ORDER BY start_at ASC
                """.trimIndent(),
                arrayOf(monthEndMs.toString(), monthStartMs.toString()),
            ).use { c ->
                val cursorCal = Calendar.getInstance()
                while (c.moveToNext()) {
                    val calId = c.getString(0) ?: ""
                    if (hidden.contains(calId)) continue
                    val startMs = c.getLong(1).coerceAtLeast(monthStartMs)
                    val rawEnd = c.getLong(2)
                    val allDay = c.getInt(3) == 1
                    val color = c.getInt(4)
                    val effectiveEnd = if (allDay) (rawEnd - 1L).coerceAtLeast(startMs) else rawEnd.coerceAtLeast(startMs)
                    val clampedEnd = effectiveEnd.coerceAtMost(monthEndMs - 1L)

                    cursorCal.timeInMillis = startMs
                    val startDay = cursorCal.get(Calendar.DAY_OF_MONTH)
                    cursorCal.timeInMillis = clampedEnd
                    val endDay = cursorCal.get(Calendar.DAY_OF_MONTH).coerceAtMost(daysInMonth)

                    for (d in startDay..endDay) {
                        if (!eventColorByDay.containsKey(d)) {
                            eventColorByDay[d] = color
                        }
                    }
                }
            }

            val prefix = String.format(Locale.US, "%04d-%02d-", year, month0 + 1)
            db.rawQuery(
                """
                SELECT due_date_key FROM tasks
                WHERE is_completed = 0 AND due_date_key LIKE ?
                """.trimIndent(),
                arrayOf("$prefix%"),
            ).use { c ->
                while (c.moveToNext()) {
                    val key = c.getString(0) ?: continue
                    val dayPart = key.substringAfterLast('-').toIntOrNull()
                    if (dayPart != null && dayPart in 1..daysInMonth) {
                        taskDays.add(dayPart)
                    }
                }
            }
        } catch (_: Exception) {
        } finally {
            db.close()
        }
        return MonthIndicators(eventColorByDay, taskDays)
    }

    fun getWidgetTasks(context: Context): List<WidgetTaskRow> {
        val db = openDb(context) ?: return emptyList()
        val list = mutableListOf<WidgetTaskRow>()
        val todayKey = todayDateKey()
        val todayStart = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis

        try {
            db.rawQuery(
                """
                SELECT id, title, due_date_key, due_minutes, priority, is_completed, completed_at
                FROM tasks
                WHERE is_completed = 0
                   OR due_date_key = ?
                   OR (completed_at IS NOT NULL AND completed_at >= ?)
                ORDER BY is_completed ASC,
                         CASE WHEN due_date_key IS NULL OR due_date_key = '' THEN 1 ELSE 0 END ASC,
                         due_date_key ASC,
                         CASE priority WHEN 'high' THEN 0 WHEN 'medium' THEN 1 ELSE 2 END ASC,
                         due_minutes ASC,
                         created_at DESC
                LIMIT 30
                """.trimIndent(),
                arrayOf(todayKey, todayStart.toString()),
            ).use { c ->
                while (c.moveToNext()) {
                    val dueKey = c.getString(2)?.takeIf { it.isNotBlank() }
                    val dueMins = if (c.isNull(3)) null else c.getInt(3)
                    val completed = c.getInt(5) == 1
                    val overdue = !completed && dueKey != null && dueKey < todayKey
                    list.add(
                        WidgetTaskRow(
                            id = c.getString(0),
                            title = c.getString(1) ?: "",
                            dueDateKey = dueKey,
                            dueMinutes = dueMins,
                            priority = c.getString(4) ?: "medium",
                            isCompleted = completed,
                            isOverdue = overdue,
                        ),
                    )
                }
            }
        } catch (_: Exception) {
        } finally {
            db.close()
        }
        return list
    }

    fun toggleTaskCompleted(context: Context, taskId: String): Boolean {
        val db = openDb(context, writable = true) ?: return false
        return try {
            var currentDone = false
            var found = false
            db.rawQuery(
                "SELECT is_completed FROM tasks WHERE id = ? LIMIT 1",
                arrayOf(taskId),
            ).use { c ->
                if (c.moveToFirst()) {
                    found = true
                    currentDone = c.getInt(0) == 1
                }
            }
            if (!found) return false

            val nextDone = !currentDone
            val values = ContentValues().apply {
                put("is_completed", if (nextDone) 1 else 0)
                if (nextDone) {
                    put("completed_at", System.currentTimeMillis())
                } else {
                    putNull("completed_at")
                }
            }
            db.update("tasks", values, "id = ?", arrayOf(taskId)) > 0
        } catch (_: Exception) {
            false
        } finally {
            db.close()
        }
    }
}
