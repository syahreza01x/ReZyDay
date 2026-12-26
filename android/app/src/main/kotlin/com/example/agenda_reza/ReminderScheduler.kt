package com.example.agenda_reza

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

object ReminderScheduler {
    private const val PREFS_NAME = "rezyday_reminders_store"
    private const val KEY_ITEMS = "scheduled_items"
    const val CHANNEL_ID = "rezyday_reminders_v1"
    private const val CHANNEL_NAME = "Pengingat ReZyDay"
    private const val CHANNEL_DESC = "Notifikasi pengingat jadwal dan tugas harian ReZyDay"

    const val EXTRA_REMINDER_ID = "extra_reminder_id"
    const val EXTRA_TITLE = "extra_title"
    const val EXTRA_BODY = "extra_body"
    const val EXTRA_KIND = "extra_kind"

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        val existing = manager.getNotificationChannel(CHANNEL_ID)
        if (existing != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            CHANNEL_NAME,
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = CHANNEL_DESC
            enableVibration(true)
        }
        manager.createNotificationChannel(channel)
    }

    fun pendingIntentUpdateFlags(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
    }

    fun schedule(
        context: Context,
        id: String,
        title: String,
        body: String,
        triggerAtMs: Long,
        kind: String,
    ) {
        if (triggerAtMs <= System.currentTimeMillis()) {
            cancel(context, id)
            return
        }

        ensureChannel(context)
        val item = JSONObject().apply {
            put("id", id)
            put("title", title)
            put("body", body)
            put("triggerAtMs", triggerAtMs)
            put("kind", kind)
        }
        saveItem(context, id, item)
        setAlarm(context, id, title, body, triggerAtMs, kind)
    }

    fun cancel(context: Context, id: String) {
        removeItem(context, id)
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            ?: return
        val pendingIntent = buildReceiverPendingIntent(context, id, "", "", "")
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
    }

    fun cancelAll(context: Context) {
        val items = loadItems(context)
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        for (i in 0 until items.length()) {
            val obj = items.optJSONObject(i) ?: continue
            val id = obj.optString("id")
            if (id.isEmpty()) continue
            val pi = buildReceiverPendingIntent(context, id, "", "", "")
            alarmManager?.cancel(pi)
            pi.cancel()
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .remove(KEY_ITEMS)
            .apply()
    }

    fun rescheduleAll(context: Context) {
        ensureChannel(context)
        val now = System.currentTimeMillis()
        val items = loadItems(context)
        val kept = JSONArray()
        for (i in 0 until items.length()) {
            val obj = items.optJSONObject(i) ?: continue
            val id = obj.optString("id")
            val triggerAtMs = obj.optLong("triggerAtMs", 0L)
            if (id.isEmpty() || triggerAtMs <= now) continue
            val title = obj.optString("title", "Pengingat ReZyDay")
            val body = obj.optString("body", "")
            val kind = obj.optString("kind", "event")
            setAlarm(context, id, title, body, triggerAtMs, kind)
            kept.put(obj)
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ITEMS, kept.toString())
            .apply()
    }

    fun removeFromRegistryOnly(context: Context, id: String) {
        removeItem(context, id)
    }

    private fun setAlarm(
        context: Context,
        id: String,
        title: String,
        body: String,
        triggerAtMs: Long,
        kind: String,
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            ?: return
        val pi = buildReceiverPendingIntent(context, id, title, body, kind)

        try {
            val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                alarmManager.canScheduleExactAlarms()
            } else {
                true
            }

            if (canExact) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                } else {
                    alarmManager.setExact(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                }
            } else {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                } else {
                    alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
                }
            }
        } catch (_: SecurityException) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
            } else {
                alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAtMs, pi)
            }
        }
    }

    private fun buildReceiverPendingIntent(
        context: Context,
        id: String,
        title: String,
        body: String,
        kind: String,
    ): PendingIntent {
        val intent = Intent(context, ReZyDayReminderReceiver::class.java).apply {
            action = "com.example.agenda_reza.REMINDER_${id.hashCode()}"
            putExtra(EXTRA_REMINDER_ID, id)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, body)
            putExtra(EXTRA_KIND, kind)
        }
        return PendingIntent.getBroadcast(
            context,
            id.hashCode(),
            intent,
            pendingIntentUpdateFlags(),
        )
    }

    private fun loadItems(context: Context): JSONArray {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_ITEMS, null) ?: return JSONArray()
        return try {
            JSONArray(raw)
        } catch (_: Exception) {
            JSONArray()
        }
    }

    private fun saveItem(context: Context, id: String, newItem: JSONObject) {
        val existing = loadItems(context)
        val updated = JSONArray()
        for (i in 0 until existing.length()) {
            val obj = existing.optJSONObject(i) ?: continue
            if (obj.optString("id") != id) {
                updated.put(obj)
            }
        }
        updated.put(newItem)
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ITEMS, updated.toString())
            .apply()
    }

    private fun removeItem(context: Context, id: String) {
        val existing = loadItems(context)
        val updated = JSONArray()
        for (i in 0 until existing.length()) {
            val obj = existing.optJSONObject(i) ?: continue
            if (obj.optString("id") != id) {
                updated.put(obj)
            }
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_ITEMS, updated.toString())
            .apply()
    }
}
