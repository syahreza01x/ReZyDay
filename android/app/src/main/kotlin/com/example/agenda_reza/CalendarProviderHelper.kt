package com.example.agenda_reza

import android.accounts.Account
import android.content.ContentResolver
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.graphics.Color
import android.os.Bundle
import android.provider.CalendarContract
import java.util.TimeZone

class CalendarProviderHelper(private val context: Context) {

    private val resolver: ContentResolver get() = context.contentResolver

    fun getCalendars(): List<Map<String, Any?>> {
        val projection = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.CALENDAR_DISPLAY_NAME,
            CalendarContract.Calendars.ACCOUNT_NAME,
            CalendarContract.Calendars.ACCOUNT_TYPE,
            CalendarContract.Calendars.OWNER_ACCOUNT,
            CalendarContract.Calendars.CALENDAR_COLOR,
            CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL,
            CalendarContract.Calendars.IS_PRIMARY,
            CalendarContract.Calendars.SYNC_EVENTS,
            CalendarContract.Calendars.VISIBLE,
        )

        val list = mutableListOf<Map<String, Any?>>()
        val sortOrder = "${CalendarContract.Calendars.IS_PRIMARY} DESC, ${CalendarContract.Calendars.CALENDAR_DISPLAY_NAME} ASC"

        resolver.query(
            CalendarContract.Calendars.CONTENT_URI,
            projection,
            "${CalendarContract.Calendars.SYNC_EVENTS} = 1 AND ${CalendarContract.Calendars.ACCOUNT_TYPE} = ? AND LOWER(${CalendarContract.Calendars.ACCOUNT_NAME}) = ?",
            arrayOf("com.google", TARGET_GOOGLE_ACCOUNT),
            sortOrder,
        )?.use { cursor ->
            val idIdx = cursor.getColumnIndexOrThrow(CalendarContract.Calendars._ID)
            val nameIdx = cursor.getColumnIndexOrThrow(CalendarContract.Calendars.CALENDAR_DISPLAY_NAME)
            val accountNameIdx = cursor.getColumnIndexOrThrow(CalendarContract.Calendars.ACCOUNT_NAME)
            val accountTypeIdx = cursor.getColumnIndexOrThrow(CalendarContract.Calendars.ACCOUNT_TYPE)
            val ownerIdx = cursor.getColumnIndexOrThrow(CalendarContract.Calendars.OWNER_ACCOUNT)
            val colorIdx = cursor.getColumnIndexOrThrow(CalendarContract.Calendars.CALENDAR_COLOR)
            val accessIdx = cursor.getColumnIndexOrThrow(CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL)
            val primaryIdx = cursor.getColumnIndexOrThrow(CalendarContract.Calendars.IS_PRIMARY)

            while (cursor.moveToNext()) {
                val id = cursor.getLong(idIdx)
                val rawName = cursor.getString(nameIdx)?.trim() ?: ""
                val accountName = cursor.getString(accountNameIdx) ?: ""
                val accountType = cursor.getString(accountTypeIdx) ?: ""
                val owner = cursor.getString(ownerIdx) ?: ""
                val rawColor = if (cursor.isNull(colorIdx)) 0xFF1565F0.toInt() else cursor.getInt(colorIdx)
                val color = normalizeOpaqueColor(rawColor)
                val access = if (cursor.isNull(accessIdx)) 0 else cursor.getInt(accessIdx)
                val isWritable = access >= CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR
                val isPrimaryFlag = !cursor.isNull(primaryIdx) && cursor.getInt(primaryIdx) == 1
                val isGoogle = accountType == "com.google"
                val isPrimary = isPrimaryFlag || (isGoogle && accountName.isNotEmpty() && accountName.equals(owner, ignoreCase = true))
                val cleanName = if (rawName.isEmpty() || rawName.contains("@") || rawName.equals(accountName, ignoreCase = true)) {
                    if (isPrimary) "Kalender Utama" else "Google Calendar"
                } else {
                    rawName
                }

                list.add(
                    mapOf(
                        "id" to id.toString(),
                        "name" to cleanName,
                        "accountName" to accountName,
                        "accountType" to accountType,
                        "colorValue" to color,
                        "isWritable" to isWritable,
                        "isPrimary" to isPrimary,
                        "isGoogle" to isGoogle,
                    ),
                )
            }
        }

        return list
    }

    fun getEvents(
        startMs: Long,
        endMs: Long,
        calendarIds: List<Long>?,
    ): List<Map<String, Any?>> {
        // Pad window by ±1 day so UTC-aligned ALL_DAY events never clip at local midnight.
        val paddedStart = startMs - ONE_DAY_MS
        val paddedEnd = endMs + ONE_DAY_MS

        val builder = CalendarContract.Instances.CONTENT_URI.buildUpon()
        ContentUris.appendId(builder, paddedStart)
        ContentUris.appendId(builder, paddedEnd)

        val projection = arrayOf(
            CalendarContract.Instances.EVENT_ID,
            CalendarContract.Instances.CALENDAR_ID,
            CalendarContract.Instances.TITLE,
            CalendarContract.Instances.DESCRIPTION,
            CalendarContract.Instances.EVENT_LOCATION,
            CalendarContract.Instances.BEGIN,
            CalendarContract.Instances.END,
            CalendarContract.Instances.ALL_DAY,
            CalendarContract.Instances.RRULE,
            CalendarContract.Instances.DISPLAY_COLOR,
            CalendarContract.Instances.STATUS,
            CalendarContract.Events.DELETED,
        )

        // NULL-safe filters: newly inserted events may have eventStatus=NULL
        // until Google Calendar's sync adapter assigns STATUS_CONFIRMED.
        val selectionParts = mutableListOf(
            "(${CalendarContract.Events.DELETED} IS NULL OR ${CalendarContract.Events.DELETED} != 1)",
            "(${CalendarContract.Instances.STATUS} IS NULL OR ${CalendarContract.Instances.STATUS} != ${CalendarContract.Events.STATUS_CANCELED})",
        )
        val selectionArgs = mutableListOf<String>()

        if (calendarIds != null) {
            if (calendarIds.isEmpty()) return emptyList()
            val placeholders = calendarIds.joinToString(",") { "?" }
            selectionParts.add("${CalendarContract.Instances.CALENDAR_ID} IN ($placeholders)")
            calendarIds.forEach { selectionArgs.add(it.toString()) }
        }

        val rawItems = mutableListOf<RawInstance>()
        val eventIds = linkedSetOf<Long>()

        resolver.query(
            builder.build(),
            projection,
            selectionParts.joinToString(" AND "),
            if (selectionArgs.isEmpty()) null else selectionArgs.toTypedArray(),
            "${CalendarContract.Instances.BEGIN} ASC",
        )?.use { cursor ->
            val eventIdIdx = cursor.getColumnIndexOrThrow(CalendarContract.Instances.EVENT_ID)
            val calIdIdx = cursor.getColumnIndexOrThrow(CalendarContract.Instances.CALENDAR_ID)
            val titleIdx = cursor.getColumnIndexOrThrow(CalendarContract.Instances.TITLE)
            val descIdx = cursor.getColumnIndexOrThrow(CalendarContract.Instances.DESCRIPTION)
            val locIdx = cursor.getColumnIndexOrThrow(CalendarContract.Instances.EVENT_LOCATION)
            val beginIdx = cursor.getColumnIndexOrThrow(CalendarContract.Instances.BEGIN)
            val endIdx = cursor.getColumnIndexOrThrow(CalendarContract.Instances.END)
            val allDayIdx = cursor.getColumnIndexOrThrow(CalendarContract.Instances.ALL_DAY)
            val rruleIdx = cursor.getColumnIndexOrThrow(CalendarContract.Instances.RRULE)
            val colorIdx = cursor.getColumnIndexOrThrow(CalendarContract.Instances.DISPLAY_COLOR)

            while (cursor.moveToNext()) {
                val eventId = cursor.getLong(eventIdIdx)
                val calId = cursor.getLong(calIdIdx)
                val title = cursor.getString(titleIdx)?.trim().takeUnless { it.isNullOrEmpty() } ?: "(Tanpa judul)"
                val desc = cursor.getString(descIdx) ?: ""
                val loc = cursor.getString(locIdx) ?: ""
                val beginMs = cursor.getLong(beginIdx)
                val endMsVal = cursor.getLong(endIdx).coerceAtLeast(beginMs)
                val isAllDay = !cursor.isNull(allDayIdx) && cursor.getInt(allDayIdx) == 1
                val rrule = cursor.getString(rruleIdx)?.takeIf { it.isNotBlank() }
                val rawColor = if (cursor.isNull(colorIdx)) 0xFF1565F0.toInt() else cursor.getInt(colorIdx)

                rawItems.add(
                    RawInstance(
                        eventId = eventId,
                        calendarId = calId,
                        title = title,
                        description = desc,
                        location = loc,
                        beginMs = beginMs,
                        endMs = endMsVal,
                        isAllDay = isAllDay,
                        rrule = rrule,
                        colorValue = normalizeOpaqueColor(rawColor),
                    ),
                )
                eventIds.add(eventId)
            }
        }

        val idList = eventIds.toList()
        val reminderMap = loadFirstReminders(idList)
        val dirtyEventIds = loadDirtyEventIds(idList)

        return rawItems.map { item ->
            mapOf(
                "eventId" to item.eventId.toString(),
                "calendarId" to item.calendarId.toString(),
                "title" to item.title,
                "description" to item.description,
                "location" to item.location,
                "startAtMs" to item.beginMs,
                "endAtMs" to item.endMs,
                "isAllDay" to item.isAllDay,
                "rrule" to item.rrule,
                "colorValue" to item.colorValue,
                "reminderMinutes" to reminderMap[item.eventId],
                "isDirty" to dirtyEventIds.contains(item.eventId),
            )
        }
    }

    fun createEvent(
        calendarId: Long,
        title: String,
        description: String,
        location: String,
        startAtMs: Long,
        endAtMs: Long,
        isAllDay: Boolean,
        rrule: String?,
        reminderMinutes: Int?,
    ): String {
        val values = buildEventValues(
            calendarId = calendarId,
            title = title,
            description = description,
            location = location,
            startAtMs = startAtMs,
            endAtMs = endAtMs,
            isAllDay = isAllDay,
            rrule = rrule,
            includeCalendarId = true,
        )

        val uri = resolver.insert(CalendarContract.Events.CONTENT_URI, values)
            ?: throw IllegalStateException("Gagal menambahkan jadwal ke kalender perangkat.")
        val eventId = ContentUris.parseId(uri)

        if (reminderMinutes != null && reminderMinutes >= 0) {
            insertReminder(eventId, reminderMinutes)
        }

        triggerSyncForCalendar(calendarId)
        return eventId.toString()
    }

    fun updateEvent(
        eventId: Long,
        calendarId: Long,
        title: String,
        description: String,
        location: String,
        startAtMs: Long,
        endAtMs: Long,
        isAllDay: Boolean,
        rrule: String?,
        reminderMinutes: Int?,
    ): Boolean {
        val values = buildEventValues(
            calendarId = calendarId,
            title = title,
            description = description,
            location = location,
            startAtMs = startAtMs,
            endAtMs = endAtMs,
            isAllDay = isAllDay,
            rrule = rrule,
            includeCalendarId = true,
        )

        val eventUri = ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, eventId)
        val rows = resolver.update(eventUri, values, null, null)

        // Sync reminder cleanly.
        resolver.delete(
            CalendarContract.Reminders.CONTENT_URI,
            "${CalendarContract.Reminders.EVENT_ID} = ? AND ${CalendarContract.Reminders.METHOD} = ?",
            arrayOf(eventId.toString(), CalendarContract.Reminders.METHOD_ALERT.toString()),
        )
        if (reminderMinutes != null && reminderMinutes >= 0) {
            insertReminder(eventId, reminderMinutes)
        }

        triggerSyncForCalendar(calendarId)
        return rows > 0
    }

    fun deleteEvent(eventId: Long): Boolean {
        val calendarId = lookupEventCalendarId(eventId)
        val eventUri = ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, eventId)
        val rows = resolver.delete(eventUri, null, null)
        if (calendarId != null) {
            triggerSyncForCalendar(calendarId)
        }
        return rows > 0
    }

    private fun buildEventValues(
        calendarId: Long,
        title: String,
        description: String,
        location: String,
        startAtMs: Long,
        endAtMs: Long,
        isAllDay: Boolean,
        rrule: String?,
        includeCalendarId: Boolean,
    ): ContentValues {
        val safeEnd = if (isAllDay) {
            maxOf(endAtMs, startAtMs + ONE_DAY_MS)
        } else {
            maxOf(endAtMs, startAtMs + 15 * 60_000L)
        }

        return ContentValues().apply {
            if (includeCalendarId) {
                put(CalendarContract.Events.CALENDAR_ID, calendarId)
            }
            put(CalendarContract.Events.TITLE, title)
            put(CalendarContract.Events.DESCRIPTION, description)
            put(CalendarContract.Events.EVENT_LOCATION, location)
            put(CalendarContract.Events.DTSTART, startAtMs)
            put(CalendarContract.Events.ALL_DAY, if (isAllDay) 1 else 0)
            put(
                CalendarContract.Events.EVENT_TIMEZONE,
                if (isAllDay) "UTC" else TimeZone.getDefault().id,
            )
            put(CalendarContract.Events.HAS_ALARM, 1)
            put(CalendarContract.Events.STATUS, CalendarContract.Events.STATUS_CONFIRMED)

            if (!rrule.isNullOrBlank()) {
                put(CalendarContract.Events.RRULE, rrule)
                put(CalendarContract.Events.DURATION, toRfcDuration(safeEnd - startAtMs, isAllDay))
                putNull(CalendarContract.Events.DTEND)
            } else {
                put(CalendarContract.Events.DTEND, safeEnd)
                putNull(CalendarContract.Events.RRULE)
                putNull(CalendarContract.Events.DURATION)
            }
        }
    }

    private fun toRfcDuration(durationMs: Long, isAllDay: Boolean): String {
        if (isAllDay) {
            val days = (durationMs / ONE_DAY_MS).coerceAtLeast(1L)
            return "P${days}D"
        }
        val minutes = (durationMs / 60_000L).coerceAtLeast(15L)
        return "PT${minutes}M"
    }

    private fun insertReminder(eventId: Long, minutes: Int) {
        val values = ContentValues().apply {
            put(CalendarContract.Reminders.EVENT_ID, eventId)
            put(CalendarContract.Reminders.MINUTES, minutes)
            put(CalendarContract.Reminders.METHOD, CalendarContract.Reminders.METHOD_ALERT)
        }
        try {
            resolver.insert(CalendarContract.Reminders.CONTENT_URI, values)
        } catch (_: Exception) {
            // Some read-only/custom providers reject reminder inserts silently.
        }
    }

    private fun loadFirstReminders(eventIds: List<Long>): Map<Long, Int> {
        if (eventIds.isEmpty()) return emptyMap()
        val result = mutableMapOf<Long, Int>()
        val chunkSize = 200
        var offset = 0
        while (offset < eventIds.size) {
            val chunk = eventIds.subList(offset, minOf(offset + chunkSize, eventIds.size))
            val placeholders = chunk.joinToString(",") { "?" }
            val args = chunk.map { it.toString() }.toTypedArray()

            try {
                resolver.query(
                    CalendarContract.Reminders.CONTENT_URI,
                    arrayOf(
                        CalendarContract.Reminders.EVENT_ID,
                        CalendarContract.Reminders.MINUTES,
                        CalendarContract.Reminders.METHOD,
                    ),
                    "${CalendarContract.Reminders.EVENT_ID} IN ($placeholders)",
                    args,
                    "${CalendarContract.Reminders.MINUTES} ASC",
                )?.use { cursor ->
                    val evIdx = cursor.getColumnIndexOrThrow(CalendarContract.Reminders.EVENT_ID)
                    val minIdx = cursor.getColumnIndexOrThrow(CalendarContract.Reminders.MINUTES)
                    while (cursor.moveToNext()) {
                        val evId = cursor.getLong(evIdx)
                        val mins = cursor.getInt(minIdx)
                        if (mins >= 0 && !result.containsKey(evId)) {
                            result[evId] = mins
                        }
                    }
                }
            } catch (_: Exception) {
                // Ignore if provider denies reminders read.
            }
            offset += chunkSize
        }
        return result
    }

    private fun loadDirtyEventIds(eventIds: List<Long>): Set<Long> {
        if (eventIds.isEmpty()) return emptySet()
        val dirtyIds = mutableSetOf<Long>()
        val chunkSize = 200
        var offset = 0
        while (offset < eventIds.size) {
            val chunk = eventIds.subList(offset, minOf(offset + chunkSize, eventIds.size))
            val placeholders = chunk.joinToString(",") { "?" }
            val args = chunk.map { it.toString() }.toTypedArray()

            try {
                resolver.query(
                    CalendarContract.Events.CONTENT_URI,
                    arrayOf(
                        CalendarContract.Events._ID,
                        CalendarContract.Events.DIRTY,
                    ),
                    "${CalendarContract.Events._ID} IN ($placeholders) AND ${CalendarContract.Events.DIRTY} = 1",
                    args,
                    null,
                )?.use { cursor ->
                    val idIdx = cursor.getColumnIndexOrThrow(CalendarContract.Events._ID)
                    while (cursor.moveToNext()) {
                        dirtyIds.add(cursor.getLong(idIdx))
                    }
                }
            } catch (_: Exception) {
                // Ignore cleanly if provider denies DIRTY column access.
            }
            offset += chunkSize
        }
        return dirtyIds
    }

    private fun lookupEventCalendarId(eventId: Long): Long? {
        return try {
            resolver.query(
                ContentUris.withAppendedId(CalendarContract.Events.CONTENT_URI, eventId),
                arrayOf(CalendarContract.Events.CALENDAR_ID),
                null,
                null,
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst()) cursor.getLong(0) else null
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun triggerSyncForCalendar(calendarId: Long) {
        try {
            resolver.query(
                ContentUris.withAppendedId(CalendarContract.Calendars.CONTENT_URI, calendarId),
                arrayOf(
                    CalendarContract.Calendars.ACCOUNT_NAME,
                    CalendarContract.Calendars.ACCOUNT_TYPE,
                ),
                null,
                null,
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val accountName = cursor.getString(0) ?: return
                    val accountType = cursor.getString(1) ?: return
                    if (accountName.isBlank() || accountType.isBlank()) return
                    val extras = Bundle().apply {
                        putBoolean(ContentResolver.SYNC_EXTRAS_EXPEDITED, true)
                        putBoolean(ContentResolver.SYNC_EXTRAS_MANUAL, true)
                        putBoolean(ContentResolver.SYNC_EXTRAS_IGNORE_SETTINGS, true)
                    }
                    ContentResolver.requestSync(
                        Account(accountName, accountType),
                        CalendarContract.AUTHORITY,
                        extras,
                    )
                }
            }
        } catch (_: Exception) {
            // Sync request is best-effort; Android sync adapter still runs automatically.
        }
    }

    fun requestSyncAllGoogleAccounts() {
        try {
            val extras = Bundle().apply {
                putBoolean(ContentResolver.SYNC_EXTRAS_EXPEDITED, true)
                putBoolean(ContentResolver.SYNC_EXTRAS_MANUAL, true)
                putBoolean(ContentResolver.SYNC_EXTRAS_IGNORE_SETTINGS, true)
            }
            ContentResolver.requestSync(
                Account(TARGET_GOOGLE_ACCOUNT, "com.google"),
                CalendarContract.AUTHORITY,
                extras,
            )
        } catch (_: Exception) {
            // Best-effort manual sync nudge.
        }
    }

    fun getSyncStatus(): Map<String, Boolean> {
        val masterAutoSync = try {
            ContentResolver.getMasterSyncAutomatically()
        } catch (_: Exception) {
            true
        }
        val calendarAutoSync = try {
            ContentResolver.getSyncAutomatically(
                Account(TARGET_GOOGLE_ACCOUNT, "com.google"),
                CalendarContract.AUTHORITY,
            )
        } catch (_: Exception) {
            true
        }
        return mapOf(
            "masterAutoSync" to masterAutoSync,
            "calendarAutoSync" to calendarAutoSync,
        )
    }

    private fun normalizeOpaqueColor(raw: Int): Int {
        val alpha = Color.alpha(raw)
        if (alpha == 0 && (raw and 0x00FFFFFF) == 0) {
            return 0xFF1565F0.toInt()
        }
        return raw or 0xFF000000.toInt()
    }

    private data class RawInstance(
        val eventId: Long,
        val calendarId: Long,
        val title: String,
        val description: String,
        val location: String,
        val beginMs: Long,
        val endMs: Long,
        val isAllDay: Boolean,
        val rrule: String?,
        val colorValue: Int,
    )

    companion object {
        private const val ONE_DAY_MS = 86_400_000L
        const val TARGET_GOOGLE_ACCOUNT = "kevinilhamsyahreza01@gmail.com"
    }
}
