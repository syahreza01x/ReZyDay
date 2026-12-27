package com.example.agenda_reza

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import com.example.agenda_reza.widgets.ReZyDayWidgetUpdater
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {

    private var quickAddChannel: MethodChannel? = null
    private var calendarChannel: MethodChannel? = null
    private var remindersChannel: MethodChannel? = null
    private var widgetsChannel: MethodChannel? = null

    private val mainHandler = Handler(Looper.getMainLooper())
    private val ioExecutor: ExecutorService = Executors.newSingleThreadExecutor()
    private lateinit var calendarHelper: CalendarProviderHelper

    private var pendingQuickAdd = false
    private var pendingWidgetAction: Map<String, String?>? = null
    private var pendingCalendarPermResult: MethodChannel.Result? = null
    private var pendingNotifPermResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        calendarHelper = CalendarProviderHelper(applicationContext)
        ReminderScheduler.ensureChannel(applicationContext)
        requestHighRefreshRate()
        ReZyDayWidgetUpdater.updateAll(applicationContext)
        handleQuickAddIntent(intent)
        handleWidgetIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleQuickAddIntent(intent)
        handleWidgetIntent(intent)
    }

    private fun handleWidgetIntent(incoming: Intent?) {
        if (incoming == null) return
        val openDate = incoming.getStringExtra(ReZyDayWidgetUpdater.EXTRA_OPEN_DATE)
        val quickAddType = incoming.getStringExtra(ReZyDayWidgetUpdater.EXTRA_QUICK_ADD_TYPE)
        if (openDate == null && quickAddType == null) return

        incoming.removeExtra(ReZyDayWidgetUpdater.EXTRA_OPEN_DATE)
        incoming.removeExtra(ReZyDayWidgetUpdater.EXTRA_QUICK_ADD_TYPE)

        val payload = mapOf(
            "openDate" to openDate,
            "quickAddType" to quickAddType,
        )
        val channel = widgetsChannel
        if (channel != null) {
            mainHandler.post {
                channel.invokeMethod("onWidgetAction", payload)
            }
        } else {
            pendingWidgetAction = payload
        }
    }

    private fun handleQuickAddIntent(incoming: Intent?) {
        if (incoming == null) return
        val isQuickAdd =
            incoming.action == ReZyDayQuickAddTileService.ACTION_QUICK_ADD ||
                incoming.getBooleanExtra(ReZyDayQuickAddTileService.EXTRA_QUICK_ADD, false)
        if (!isQuickAdd) return

        incoming.removeExtra(ReZyDayQuickAddTileService.EXTRA_QUICK_ADD)
        if (incoming.action == ReZyDayQuickAddTileService.ACTION_QUICK_ADD) {
            incoming.action = Intent.ACTION_MAIN
        }

        val channel = quickAddChannel
        if (channel != null) {
            mainHandler.post {
                channel.invokeMethod("onQuickAddRequested", null)
            }
        } else {
            pendingQuickAdd = true
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        calendarHelper = CalendarProviderHelper(applicationContext)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        quickAddChannel = MethodChannel(messenger, CHANNEL_QUICK_ADD).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "consumePendingQuickAdd" -> {
                        val value = pendingQuickAdd
                        pendingQuickAdd = false
                        result.success(value)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        calendarChannel = MethodChannel(messenger, CHANNEL_CALENDAR).apply {
            setMethodCallHandler { call, result ->
                handleCalendarMethod(call.method, call.arguments, result)
            }
        }

        remindersChannel = MethodChannel(messenger, CHANNEL_REMINDERS).apply {
            setMethodCallHandler { call, result ->
                handleReminderMethod(call.method, call.arguments, result)
            }
        }

        widgetsChannel = MethodChannel(messenger, CHANNEL_WIDGETS).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "refreshWidgets" -> {
                        ReZyDayWidgetUpdater.updateAll(applicationContext)
                        result.success(true)
                    }
                    "consumePendingWidgetAction" -> {
                        val action = pendingWidgetAction
                        pendingWidgetAction = null
                        result.success(action)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun handleCalendarMethod(
        method: String,
        arguments: Any?,
        result: MethodChannel.Result,
    ) {
        when (method) {
            "hasCalendarPermission" -> {
                result.success(hasCalendarPermissions())
            }
            "requestCalendarPermission" -> {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || hasCalendarPermissions()) {
                    result.success(true)
                    return
                }
                if (pendingCalendarPermResult != null) {
                    result.success(false)
                    return
                }
                pendingCalendarPermResult = result
                requestPermissions(
                    arrayOf(
                        Manifest.permission.READ_CALENDAR,
                        Manifest.permission.WRITE_CALENDAR,
                    ),
                    REQUEST_CALENDAR_PERMS,
                )
            }
            "getCalendars" -> {
                if (!hasCalendarPermissions()) {
                    result.error("NO_PERMISSION", "Izin akses kalender belum diberikan.", null)
                    return
                }
                runIo(result) { calendarHelper.getCalendars() }
            }
            "getEvents" -> {
                if (!hasCalendarPermissions()) {
                    result.error("NO_PERMISSION", "Izin akses kalender belum diberikan.", null)
                    return
                }
                @Suppress("UNCHECKED_CAST")
                val args = arguments as? Map<String, Any?> ?: emptyMap()
                val startMs = (args["startMs"] as? Number)?.toLong() ?: 0L
                val endMs = (args["endMs"] as? Number)?.toLong() ?: 0L
                @Suppress("UNCHECKED_CAST")
                val rawIds = args["calendarIds"] as? List<String>
                val calIds = rawIds?.mapNotNull { it.toLongOrNull() }
                runIo(result) { calendarHelper.getEvents(startMs, endMs, calIds) }
            }
            "createEvent" -> {
                if (!hasCalendarPermissions()) {
                    result.error("NO_PERMISSION", "Izin tulis kalender belum diberikan.", null)
                    return
                }
                @Suppress("UNCHECKED_CAST")
                val args = arguments as? Map<String, Any?> ?: emptyMap()
                val calId = (args["calendarId"] as? String)?.toLongOrNull()
                val title = args["title"] as? String ?: ""
                val description = args["description"] as? String ?: ""
                val location = args["location"] as? String ?: ""
                val startAtMs = (args["startAtMs"] as? Number)?.toLong() ?: 0L
                val endAtMs = (args["endAtMs"] as? Number)?.toLong() ?: startAtMs
                val isAllDay = args["isAllDay"] as? Boolean ?: false
                val rrule = args["rrule"] as? String
                val reminderMinutes = (args["reminderMinutes"] as? Number)?.toInt()

                if (calId == null || title.isBlank()) {
                    result.error("INVALID_ARGS", "Kalender dan judul jadwal wajib diisi.", null)
                    return
                }
                runIo(result) {
                    calendarHelper.createEvent(
                        calendarId = calId,
                        title = title,
                        description = description,
                        location = location,
                        startAtMs = startAtMs,
                        endAtMs = endAtMs,
                        isAllDay = isAllDay,
                        rrule = rrule,
                        reminderMinutes = reminderMinutes,
                    )
                }
            }
            "updateEvent" -> {
                if (!hasCalendarPermissions()) {
                    result.error("NO_PERMISSION", "Izin tulis kalender belum diberikan.", null)
                    return
                }
                @Suppress("UNCHECKED_CAST")
                val args = arguments as? Map<String, Any?> ?: emptyMap()
                val eventId = (args["eventId"] as? String)?.toLongOrNull()
                val calId = (args["calendarId"] as? String)?.toLongOrNull()
                val title = args["title"] as? String ?: ""
                val description = args["description"] as? String ?: ""
                val location = args["location"] as? String ?: ""
                val startAtMs = (args["startAtMs"] as? Number)?.toLong() ?: 0L
                val endAtMs = (args["endAtMs"] as? Number)?.toLong() ?: startAtMs
                val isAllDay = args["isAllDay"] as? Boolean ?: false
                val rrule = args["rrule"] as? String
                val reminderMinutes = (args["reminderMinutes"] as? Number)?.toInt()

                if (eventId == null || calId == null || title.isBlank()) {
                    result.error("INVALID_ARGS", "ID jadwal, kalender, dan judul wajib diisi.", null)
                    return
                }
                runIo(result) {
                    calendarHelper.updateEvent(
                        eventId = eventId,
                        calendarId = calId,
                        title = title,
                        description = description,
                        location = location,
                        startAtMs = startAtMs,
                        endAtMs = endAtMs,
                        isAllDay = isAllDay,
                        rrule = rrule,
                        reminderMinutes = reminderMinutes,
                    )
                }
            }
            "deleteEvent" -> {
                if (!hasCalendarPermissions()) {
                    result.error("NO_PERMISSION", "Izin tulis kalender belum diberikan.", null)
                    return
                }
                @Suppress("UNCHECKED_CAST")
                val args = arguments as? Map<String, Any?> ?: emptyMap()
                val eventId = (args["eventId"] as? String)?.toLongOrNull()
                if (eventId == null) {
                    result.error("INVALID_ARGS", "ID jadwal tidak valid.", null)
                    return
                }
                runIo(result) { calendarHelper.deleteEvent(eventId) }
            }
            "requestSync" -> {
                if (!hasCalendarPermissions()) {
                    result.success(false)
                    return
                }
                runIo(result) {
                    calendarHelper.requestSyncAllGoogleAccounts()
                    true
                }
            }
            "getSyncStatus" -> {
                result.success(calendarHelper.getSyncStatus())
            }
            else -> result.notImplemented()
        }
    }

    private fun handleReminderMethod(
        method: String,
        arguments: Any?,
        result: MethodChannel.Result,
    ) {
        when (method) {
            "hasNotificationPermission" -> {
                result.success(hasNotificationPermission())
            }
            "requestNotificationPermission" -> {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU || hasNotificationPermission()) {
                    result.success(true)
                    return
                }
                if (pendingNotifPermResult != null) {
                    result.success(false)
                    return
                }
                pendingNotifPermResult = result
                requestPermissions(
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    REQUEST_NOTIF_PERM,
                )
            }
            "scheduleReminder" -> {
                @Suppress("UNCHECKED_CAST")
                val args = arguments as? Map<String, Any?> ?: emptyMap()
                val id = args["id"] as? String ?: ""
                val title = args["title"] as? String ?: "Pengingat ReZyDay"
                val body = args["body"] as? String ?: ""
                val triggerAtMs = (args["triggerAtMs"] as? Number)?.toLong() ?: 0L
                val kind = args["kind"] as? String ?: "event"
                if (id.isBlank()) {
                    result.success(false)
                    return
                }
                ReminderScheduler.schedule(applicationContext, id, title, body, triggerAtMs, kind)
                result.success(true)
            }
            "cancelReminder" -> {
                @Suppress("UNCHECKED_CAST")
                val args = arguments as? Map<String, Any?> ?: emptyMap()
                val id = args["id"] as? String ?: ""
                if (id.isNotBlank()) {
                    ReminderScheduler.cancel(applicationContext, id)
                }
                result.success(true)
            }
            "cancelAllReminders" -> {
                ReminderScheduler.cancelAll(applicationContext)
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun runIo(result: MethodChannel.Result, block: () -> Any?) {
        ioExecutor.execute {
            try {
                val value = block()
                mainHandler.post { result.success(value) }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error("CALENDAR_ERROR", e.localizedMessage ?: "Terjadi kesalahan kalender.", null)
                }
            }
        }
    }

    private fun hasCalendarPermissions(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val read = checkSelfPermission(Manifest.permission.READ_CALENDAR) == PackageManager.PERMISSION_GRANTED
        val write = checkSelfPermission(Manifest.permission.WRITE_CALENDAR) == PackageManager.PERMISSION_GRANTED
        return read && write
    }

    private fun hasNotificationPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        when (requestCode) {
            REQUEST_CALENDAR_PERMS -> {
                val granted = grantResults.isNotEmpty() &&
                    grantResults.all { it == PackageManager.PERMISSION_GRANTED }
                pendingCalendarPermResult?.success(granted)
                pendingCalendarPermResult = null
            }
            REQUEST_NOTIF_PERM -> {
                val granted = grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
                pendingNotifPermResult?.success(granted)
                pendingNotifPermResult = null
            }
        }
    }

    override fun onDestroy() {
        quickAddChannel?.setMethodCallHandler(null)
        calendarChannel?.setMethodCallHandler(null)
        remindersChannel?.setMethodCallHandler(null)
        widgetsChannel?.setMethodCallHandler(null)
        quickAddChannel = null
        calendarChannel = null
        remindersChannel = null
        widgetsChannel = null
        ioExecutor.shutdown()
        super.onDestroy()
    }

    private fun requestHighRefreshRate() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        val currentDisplay = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay
        } ?: return

        val bestMode = currentDisplay.supportedModes.maxByOrNull { it.refreshRate } ?: return
        val params = window.attributes
        params.preferredDisplayModeId = bestMode.modeId
        params.preferredRefreshRate = bestMode.refreshRate
        window.attributes = params
    }

    companion object {
        private const val CHANNEL_QUICK_ADD = "rezyday/quick_add"
        private const val CHANNEL_CALENDAR = "rezyday/calendar"
        private const val CHANNEL_REMINDERS = "rezyday/reminders"
        private const val CHANNEL_WIDGETS = "rezyday/widgets"
        private const val REQUEST_CALENDAR_PERMS = 2001
        private const val REQUEST_NOTIF_PERM = 2002
    }
}
