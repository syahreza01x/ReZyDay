import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/agenda_models.dart';
import '../utils/formatters.dart';
import 'app_database.dart';
import 'calendar_bridge.dart';
import 'quick_add_bridge.dart';
import 'reminder_bridge.dart';
import 'widget_bridge.dart';

class AgendaStore extends ChangeNotifier {
  AgendaStore({
    required AppDatabase database,
    SharedPreferences? preferences,
    CalendarBridge? calendarBridge,
    ReminderBridge? reminderBridge,
    QuickAddBridge? quickAddBridge,
    WidgetBridge? widgetBridge,
  })  : _db = database,
        _prefs = preferences,
        _calendarBridge = calendarBridge ?? CalendarBridge(),
        _reminderBridge = reminderBridge ?? ReminderBridge(),
        _quickAddBridge = quickAddBridge ?? QuickAddBridge(),
        _widgetBridge = widgetBridge ?? WidgetBridge();

  final AppDatabase _db;
  SharedPreferences? _prefs;
  final CalendarBridge _calendarBridge;
  final ReminderBridge _reminderBridge;
  final QuickAddBridge _quickAddBridge;
  final WidgetBridge _widgetBridge;

  static const _prefThemeKey = 'rezyday_theme_preset';
  static const _prefLastSyncKey = 'rezyday_last_sync_ms';
  static const _prefRemindersEnabledKey = 'rezyday_local_reminders_enabled';
  static const _prefRemindGoogleEventsKey = 'rezyday_remind_google_events';

  List<CalendarAccount> _calendars = const [];
  List<AgendaEvent> _events = const [];
  List<TaskItem> _tasks = const [];
  List<DailyNote> _notes = const [];

  PersonaThemePreset _themePreset = PersonaThemePreset.tatsumi;
  bool _isLoading = true;
  bool _isSyncing = false;
  bool _calendarPermissionGranted = false;
  bool _notificationPermissionGranted = false;
  bool _deviceAutoSyncEnabled = true;
  bool _localRemindersEnabled = true;
  bool _remindGoogleEventsLocally = false;
  DateTime? _lastSyncAt;
  String? _lastSyncError;
  int _idCounter = 0;
  Timer? _postWriteSyncTimer;

  List<CalendarAccount> get calendars => List.unmodifiable(_calendars);
  List<AgendaEvent> get events => List.unmodifiable(_events);
  List<TaskItem> get tasks => List.unmodifiable(_tasks);
  List<DailyNote> get notes => List.unmodifiable(_notes);

  PersonaThemePreset get themePreset => _themePreset;
  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  bool get calendarPermissionGranted => _calendarPermissionGranted;
  bool get notificationPermissionGranted => _notificationPermissionGranted;
  bool get deviceAutoSyncEnabled => _deviceAutoSyncEnabled;
  bool get localRemindersEnabled => _localRemindersEnabled;
  bool get remindGoogleEventsLocally => _remindGoogleEventsLocally;
  DateTime? get lastSyncAt => _lastSyncAt;
  String? get lastSyncError => _lastSyncError;
  bool get isCalendarSupported => _calendarBridge.isSupported;
  QuickAddBridge get quickAddBridge => _quickAddBridge;
  WidgetBridge get widgetBridge => _widgetBridge;

  int get pendingSyncCount => _events.where((e) {
        if (e.syncStatus.needsPushToDevice) return true;
        if (e.syncStatus == EventSyncStatus.pendingUpload &&
            !_deviceAutoSyncEnabled) {
          return true;
        }
        return false;
      }).length;

  @override
  void dispose() {
    _postWriteSyncTimer?.cancel();
    super.dispose();
  }

  void _schedulePostWriteSync(DateTime anchor) {
    if (!_calendarBridge.isSupported || !_calendarPermissionGranted) return;
    _postWriteSyncTimer?.cancel();
    _postWriteSyncTimer = Timer(const Duration(seconds: 4), () {
      syncCalendarsAndEvents(anchor: anchor);
    });
  }

  List<CalendarAccount> get writableCalendars =>
      _calendars.where((c) => c.isWritable).toList();

  CalendarAccount? get defaultWriteCalendar {
    for (final c in _calendars) {
      if (c.isDefaultWrite && c.isWritable) return c;
    }
    for (final c in _calendars) {
      if (c.isGoogle && c.isPrimary && c.isWritable) return c;
    }
    for (final c in _calendars) {
      if (c.isWritable) return c;
    }
    return null;
  }

  CalendarAccount? calendarById(String id) {
    for (final c in _calendars) {
      if (c.id == id) return c;
    }
    return null;
  }

  Set<String> get _hiddenCalendarIds => {
        for (final c in _calendars)
          if (!c.isVisible) c.id,
      };

  String _nextId(String prefix) {
    _idCounter += 1;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    try {
      _prefs ??= await SharedPreferences.getInstance();
      final savedTheme = _prefs?.getString(_prefThemeKey);
      _themePreset = savedTheme == PersonaThemePreset.shibuya.name
          ? PersonaThemePreset.shibuya
          : PersonaThemePreset.tatsumi;

      final syncMs = _prefs?.getInt(_prefLastSyncKey);
      if (syncMs != null && syncMs > 0) {
        _lastSyncAt = DateTime.fromMillisecondsSinceEpoch(syncMs);
      }
      _localRemindersEnabled =
          _prefs?.getBool(_prefRemindersEnabledKey) ?? true;
      _remindGoogleEventsLocally =
          _prefs?.getBool(_prefRemindGoogleEventsKey) ?? false;
    } catch (_) {}

    await reload();
    await refreshPermissions();
    _isLoading = false;
    notifyListeners();

    if (_calendarPermissionGranted) {
      // Non-blocking initial sync so UI paints immediately from SQLite.
      syncCalendarsAndEvents();
    }
  }

  Future<void> reload() async {
    final results = await Future.wait([
      _db.getCalendars(),
      _db.getEvents(),
      _db.getTasks(),
      _db.getNotes(),
    ]);
    _calendars = results[0] as List<CalendarAccount>;
    _events = results[1] as List<AgendaEvent>;
    _tasks = results[2] as List<TaskItem>;
    _notes = results[3] as List<DailyNote>;
    notifyListeners();
  }

  Future<void> refreshPermissions() async {
    final calPerm = await _calendarBridge.hasPermission();
    final notifPerm = await _reminderBridge.hasPermission();
    final syncStatus = await _calendarBridge.getSyncStatus();
    final autoSync = syncStatus.masterAutoSync;
    if (calPerm != _calendarPermissionGranted ||
        notifPerm != _notificationPermissionGranted ||
        autoSync != _deviceAutoSyncEnabled) {
      _calendarPermissionGranted = calPerm;
      _notificationPermissionGranted = notifPerm;
      _deviceAutoSyncEnabled = autoSync;
      notifyListeners();
    }
  }

  Future<bool> requestCalendarPermissionAndSync() async {
    final granted = await _calendarBridge.requestPermission();
    _calendarPermissionGranted = granted;
    notifyListeners();
    if (granted) {
      await syncCalendarsAndEvents();
    }
    return granted;
  }

  Future<bool> requestNotificationPermission() async {
    final granted = await _reminderBridge.requestPermission();
    _notificationPermissionGranted = granted;
    notifyListeners();
    if (granted && _localRemindersEnabled) {
      await rescheduleAllReminders();
    }
    return granted;
  }

  Future<void> setThemePreset(PersonaThemePreset preset) async {
    if (_themePreset == preset) return;
    _themePreset = preset;
    notifyListeners();
    try {
      await _prefs?.setString(_prefThemeKey, preset.name);
    } catch (_) {}
    await _widgetBridge.refreshWidgets();
  }

  Future<void> toggleThemePreset() => setThemePreset(
        _themePreset == PersonaThemePreset.tatsumi
            ? PersonaThemePreset.shibuya
            : PersonaThemePreset.tatsumi,
      );

  Future<void> setLocalRemindersEnabled(bool enabled) async {
    _localRemindersEnabled = enabled;
    notifyListeners();
    try {
      await _prefs?.setBool(_prefRemindersEnabledKey, enabled);
    } catch (_) {}
    if (enabled) {
      await rescheduleAllReminders();
    } else {
      await _reminderBridge.cancelAll();
    }
  }

  Future<void> setRemindGoogleEventsLocally(bool enabled) async {
    _remindGoogleEventsLocally = enabled;
    notifyListeners();
    try {
      await _prefs?.setBool(_prefRemindGoogleEventsKey, enabled);
    } catch (_) {}
    await rescheduleAllReminders();
  }

  Future<void> toggleCalendarVisibility(String calendarId) async {
    final cal = calendarById(calendarId);
    if (cal == null) return;
    await _db.setCalendarVisibility(calendarId, !cal.isVisible);
    await reload();
    await _widgetBridge.refreshWidgets();
  }

  Future<void> setDefaultWriteCalendar(String? calendarId) async {
    await _db.setDefaultWriteCalendar(calendarId);
    await reload();
  }

  // ─────────────────────── Google Calendar Sync ───────────────────────

  Future<String?> syncCalendarsAndEvents({DateTime? anchor}) async {
    if (_isSyncing) return null;
    if (!_calendarBridge.isSupported) {
      _lastSyncError = null;
      return 'Sinkronisasi Google Calendar aktif di perangkat Android.';
    }

    final hasPerm = await _calendarBridge.hasPermission();
    _calendarPermissionGranted = hasPerm;
    if (!hasPerm) {
      _lastSyncError = 'Izin akses kalender belum diaktifkan.';
      notifyListeners();
      return _lastSyncError;
    }

    _isSyncing = true;
    _lastSyncError = null;
    notifyListeners();

    try {
      // 1. Push pending offline changes first.
      await _pushPendingEvents();

      // 1b. Read Android Auto-Sync status so the UI can surface clear guidance.
      final syncStatus = await _calendarBridge.getSyncStatus();
      _deviceAutoSyncEnabled = syncStatus.masterAutoSync;

      // 2. Refresh calendar list restricted strictly to the target Google account.
      final rawCalendars = await _calendarBridge.getCalendars();
      final deviceCalendars = rawCalendars
          .where((c) =>
              c.isGoogle &&
              c.accountName.toLowerCase() == kTargetGoogleAccount.toLowerCase())
          .toList();

      // Anti-wipe safeguard: never wipe cached local calendars/events if the
      // device provider temporarily returns an empty calendar list.
      if (deviceCalendars.isNotEmpty) {
        await _db.upsertCalendars(deviceCalendars);

        // 3. Pull event instances in a generous window around anchor/now.
        final ref = dateOnly(anchor ?? DateTime.now());
        final windowStart = ref.subtract(const Duration(days: 90));
        final windowEnd = ref.add(const Duration(days: 210));
        final allIds = deviceCalendars.map((c) => c.id).toList();
        final fetched = await _calendarBridge.getEvents(
          start: windowStart,
          end: windowEnd,
          calendarIds: allIds,
        );

        await _db.replaceSyncedEventsInWindow(
          windowStart: windowStart,
          windowEnd: windowEnd,
          incoming: fetched,
          allowDeleteMissing: true,
        );
        await _db.purgeSyncedEventsNotInCalendars(allIds.toSet());
      } else {
        _lastSyncError =
            'Kalender Google utama tidak terbaca — data lokal tetap dipertahankan.';
      }

      // 4. Ask Android sync adapter to sync with Google servers (ignoring Auto-Sync off).
      await _calendarBridge.requestSync();

      _lastSyncAt = DateTime.now();
      try {
        await _prefs?.setInt(
          _prefLastSyncKey,
          _lastSyncAt!.millisecondsSinceEpoch,
        );
      } catch (_) {}

      await reload();
      await rescheduleAllReminders();
      await _widgetBridge.refreshWidgets();
      return null;
    } catch (e) {
      _lastSyncError = 'Gagal sinkronisasi kalender: $e';
      await reload();
      return _lastSyncError;
    } finally {
      _isSyncing = false;
      notifyListeners();
    }
  }

  Future<void> _pushPendingEvents() async {
    final pending = await _db.getPendingSyncEvents();
    for (final ev in pending) {
      try {
        switch (ev.syncStatus) {
          case EventSyncStatus.pendingCreate:
            if (ev.isLocal) continue;
            final newDeviceId = await _calendarBridge.createEvent(ev);
            await _db.deleteEventById(ev.id);
            final uploaded = ev.copyWith(
              id: ev.isRecurring
                  ? 'gcal_${newDeviceId}_${ev.startAt.millisecondsSinceEpoch}'
                  : 'gcal_$newDeviceId',
              deviceEventId: newDeviceId,
              syncStatus: EventSyncStatus.pendingUpload,
              updatedAt: DateTime.now(),
            );
            await _db.upsertEvent(uploaded);
          case EventSyncStatus.pendingUpdate:
            if (ev.isLocal || ev.deviceEventId == null) continue;
            await _calendarBridge.updateEvent(ev);
            await _db.upsertEvent(
              ev.copyWith(
                syncStatus: EventSyncStatus.pendingUpload,
                updatedAt: DateTime.now(),
              ),
            );
          case EventSyncStatus.pendingDelete:
            if (ev.deviceEventId != null) {
              await _calendarBridge.deleteEvent(ev.deviceEventId!);
            }
            await _db.deleteEventById(ev.id);
          case EventSyncStatus.pendingUpload:
          case EventSyncStatus.synced:
          case EventSyncStatus.localOnly:
            break;
        }
      } catch (_) {
        // Leave pending row untouched so the next sync retries cleanly.
      }
    }
  }

  // ─────────────────────────── Events CRUD ───────────────────────────

  Future<AgendaEvent> saveEvent({
    AgendaEvent? existing,
    required String calendarId,
    required String title,
    String description = '',
    String location = '',
    required DateTime startAt,
    required DateTime endAt,
    bool isAllDay = false,
    String? rrule,
    required int colorValue,
    int? reminderMinutes,
  }) async {
    final now = DateTime.now();
    final isLocalTarget = calendarId == kLocalCalendarId;

    var normalizedStart = startAt;
    var normalizedEnd = endAt;
    if (isAllDay) {
      normalizedStart = dateOnly(startAt);
      final endDate = dateOnly(endAt);
      normalizedEnd = endDate.isAfter(normalizedStart)
          ? endDate
          : normalizedStart.add(const Duration(days: 1));
    } else if (!normalizedEnd.isAfter(normalizedStart)) {
      normalizedEnd = normalizedStart.add(const Duration(minutes: 60));
    }

    final cleanRrule = (rrule != null && rrule.trim().isNotEmpty) ? rrule.trim() : null;
    final cleanTitle = title.trim();

    if (existing == null) {
      var item = AgendaEvent(
        id: _nextId('ev'),
        calendarId: calendarId,
        title: cleanTitle,
        description: description.trim(),
        location: location.trim(),
        startAt: normalizedStart,
        endAt: normalizedEnd,
        isAllDay: isAllDay,
        rrule: cleanRrule,
        colorValue: colorValue,
        reminderMinutes: reminderMinutes,
        syncStatus:
            isLocalTarget ? EventSyncStatus.localOnly : EventSyncStatus.pendingCreate,
        updatedAt: now,
      );

      if (!isLocalTarget && _calendarPermissionGranted && _calendarBridge.isSupported) {
        try {
          final deviceId = await _calendarBridge.createEvent(item);
          item = item.copyWith(
            id: cleanRrule != null
                ? 'gcal_${deviceId}_${normalizedStart.millisecondsSinceEpoch}'
                : 'gcal_$deviceId',
            deviceEventId: deviceId,
            syncStatus: EventSyncStatus.pendingUpload,
          );
        } catch (_) {
          // Keep as pendingCreate so offline work is never lost.
        }
      }

      await _db.upsertEvent(item);
      await reload();
      await _syncEventReminder(item);
      await _widgetBridge.refreshWidgets();
      if (!isLocalTarget) {
        _schedulePostWriteSync(normalizedStart);
      }
      return item;
    }

    // Updating an existing event.
    var updated = existing.copyWith(
      calendarId: calendarId,
      title: cleanTitle,
      description: description.trim(),
      location: location.trim(),
      startAt: normalizedStart,
      endAt: normalizedEnd,
      isAllDay: isAllDay,
      rrule: cleanRrule,
      clearRrule: cleanRrule == null,
      colorValue: colorValue,
      reminderMinutes: reminderMinutes,
      clearReminder: reminderMinutes == null,
      updatedAt: now,
    );

    if (isLocalTarget) {
      updated = updated.copyWith(
        clearDeviceEventId: true,
        syncStatus: EventSyncStatus.localOnly,
      );
      if (existing.deviceEventId != null && _calendarPermissionGranted) {
        try {
          await _calendarBridge.deleteEvent(existing.deviceEventId!);
        } catch (_) {}
      }
    } else if (existing.deviceEventId != null) {
      updated = updated.copyWith(syncStatus: EventSyncStatus.pendingUpdate);
      if (_calendarPermissionGranted && _calendarBridge.isSupported) {
        try {
          await _calendarBridge.updateEvent(updated);
          updated = updated.copyWith(syncStatus: EventSyncStatus.pendingUpload);
        } catch (_) {}
      }
    } else {
      updated = updated.copyWith(syncStatus: EventSyncStatus.pendingCreate);
      if (_calendarPermissionGranted && _calendarBridge.isSupported) {
        try {
          final deviceId = await _calendarBridge.createEvent(updated);
          updated = updated.copyWith(
            deviceEventId: deviceId,
            syncStatus: EventSyncStatus.pendingUpload,
          );
        } catch (_) {}
      }
    }

    await _db.upsertEvent(updated);
    await reload();
    await _syncEventReminder(updated);
    await _widgetBridge.refreshWidgets();
    if (!isLocalTarget) {
      _schedulePostWriteSync(normalizedStart);
    }
    return updated;
  }

  Future<void> deleteEvent(AgendaEvent event) async {
    await _reminderBridge.cancel('ev_${event.id}');
    if (event.deviceEventId == null || event.isLocal) {
      await _db.deleteEventById(event.id);
      await reload();
      await _widgetBridge.refreshWidgets();
      return;
    }

    if (_calendarPermissionGranted && _calendarBridge.isSupported) {
      try {
        await _calendarBridge.deleteEvent(event.deviceEventId!);
        // Also remove any cached recurring instances sharing this master ID.
        for (final other in _events) {
          if (other.deviceEventId == event.deviceEventId) {
            await _reminderBridge.cancel('ev_${other.id}');
            await _db.deleteEventById(other.id);
          }
        }
        await reload();
        await _widgetBridge.refreshWidgets();
        _schedulePostWriteSync(event.startAt);
        return;
      } catch (_) {}
    }

    await _db.upsertEvent(
      event.copyWith(
        syncStatus: EventSyncStatus.pendingDelete,
        updatedAt: DateTime.now(),
      ),
    );
    await reload();
    await _widgetBridge.refreshWidgets();
  }

  // ─────────────────────────── Tasks CRUD ───────────────────────────

  Future<TaskItem> addTask({
    required String title,
    String notes = '',
    String? dueDateKey,
    int? dueMinutes,
    TaskPriority priority = TaskPriority.medium,
    int? reminderMinutes,
  }) async {
    final item = TaskItem(
      id: _nextId('task'),
      title: title.trim(),
      notes: notes.trim(),
      dueDateKey: dueDateKey,
      dueMinutes: dueMinutes,
      priority: priority,
      reminderMinutes: reminderMinutes,
      createdAt: DateTime.now(),
    );
    await _db.upsertTask(item);
    await reload();
    await _syncTaskReminder(item);
    await _widgetBridge.refreshWidgets();
    return item;
  }

  Future<void> updateTask(TaskItem updated) async {
    await _db.upsertTask(updated);
    await reload();
    await _syncTaskReminder(updated);
    await _widgetBridge.refreshWidgets();
  }

  Future<void> toggleTaskCompleted(TaskItem task) async {
    final nextDone = !task.isCompleted;
    final updated = task.copyWith(
      isCompleted: nextDone,
      completedAt: nextDone ? DateTime.now() : null,
      clearCompletedAt: !nextDone,
    );
    await _db.upsertTask(updated);
    await reload();
    await _syncTaskReminder(updated);
    await _widgetBridge.refreshWidgets();
  }

  Future<void> deleteTask(TaskItem task) async {
    await _reminderBridge.cancel('task_${task.id}');
    await _db.deleteTaskById(task.id);
    await reload();
    await _widgetBridge.refreshWidgets();
  }

  // ─────────────────────────── Daily Notes CRUD ───────────────────────────

  Future<DailyNote> addNote({
    required String dateKey,
    String title = '',
    required String content,
    NoteMood mood = NoteMood.good,
    String tag = 'Harian',
  }) async {
    final now = DateTime.now();
    final item = DailyNote(
      id: _nextId('note'),
      dateKey: dateKey,
      title: title.trim(),
      content: content.trim(),
      mood: mood,
      tag: tag,
      createdAt: now,
      updatedAt: now,
    );
    await _db.upsertNote(item);
    await reload();
    return item;
  }

  Future<void> updateNote(DailyNote note) async {
    final updated = note.copyWith(updatedAt: DateTime.now());
    await _db.upsertNote(updated);
    await reload();
  }

  Future<void> deleteNote(String noteId) async {
    await _db.deleteNoteById(noteId);
    await reload();
  }

  // ─────────────────────────── Reminders ───────────────────────────

  Future<void> rescheduleAllReminders() async {
    if (!_reminderBridge.isSupported || !_localRemindersEnabled) return;
    for (final ev in _events) {
      await _syncEventReminder(ev);
    }
    for (final task in _tasks) {
      await _syncTaskReminder(task);
    }
  }

  Future<void> _syncEventReminder(AgendaEvent ev) async {
    final key = 'ev_${ev.id}';
    if (!_localRemindersEnabled ||
        ev.reminderMinutes == null ||
        ev.syncStatus == EventSyncStatus.pendingDelete) {
      await _reminderBridge.cancel(key);
      return;
    }
    if (!ev.isLocal && !_remindGoogleEventsLocally) {
      await _reminderBridge.cancel(key);
      return;
    }
    final triggerAt = ev.isAllDay
        ? DateTime(ev.startAt.year, ev.startAt.month, ev.startAt.day, 8, 0)
            .subtract(Duration(minutes: ev.reminderMinutes!))
        : ev.startAt.subtract(Duration(minutes: ev.reminderMinutes!));
    if (triggerAt.isBefore(DateTime.now())) {
      await _reminderBridge.cancel(key);
      return;
    }
    await _reminderBridge.schedule(
      id: key,
      title: ev.title,
      body: ev.location.isNotEmpty
          ? '${formatEventTimeRange(ev)} · ${ev.location}'
          : formatEventTimeRange(ev),
      triggerAt: triggerAt,
      kind: 'event',
    );
  }

  Future<void> _syncTaskReminder(TaskItem task) async {
    final key = 'task_${task.id}';
    if (!_localRemindersEnabled ||
        task.isCompleted ||
        task.reminderMinutes == null ||
        task.dueDateTime == null) {
      await _reminderBridge.cancel(key);
      return;
    }
    final triggerAt =
        task.dueDateTime!.subtract(Duration(minutes: task.reminderMinutes!));
    if (triggerAt.isBefore(DateTime.now())) {
      await _reminderBridge.cancel(key);
      return;
    }
    await _reminderBridge.schedule(
      id: key,
      title: 'Tugas: ${task.title}',
      body: task.notes.isNotEmpty
          ? task.notes
          : 'Tenggat ${formatMinutesHm(task.dueMinutes ?? 9 * 60)}',
      triggerAt: triggerAt,
      kind: 'task',
    );
  }

  // ─────────────────────────── Queries ───────────────────────────

  /// Returns a clean label for secondary sub-calendars only, never showing emails.
  String? eventCalendarBadge(AgendaEvent event) {
    if (event.isLocal) return 'Lokal';
    final cal = calendarById(event.calendarId);
    if (cal == null || cal.isPrimary) return null;
    if (cal.name.contains('@') || cal.name == 'Kalender Utama' || cal.name == 'Google Calendar') {
      return null;
    }
    return cal.name;
  }

  List<AgendaEvent> eventsOnDate(DateTime day) {
    final hidden = _hiddenCalendarIds;
    final items = _events
        .where((e) =>
            e.syncStatus != EventSyncStatus.pendingDelete &&
            !hidden.contains(e.calendarId) &&
            e.occursOnDate(day))
        .toList()
      ..sort((a, b) {
        if (a.isAllDay != b.isAllDay) return a.isAllDay ? -1 : 1;
        return a.startAt.compareTo(b.startAt);
      });
    return items;
  }

  List<int> eventDotColorsOnDate(DateTime day) {
    final colors = <int>[];
    for (final ev in eventsOnDate(day)) {
      if (!colors.contains(ev.colorValue)) {
        colors.add(ev.colorValue);
      }
      if (colors.length >= 3) break;
    }
    return colors;
  }

  List<TaskItem> tasksOnDate(DateTime day) {
    final key = dateKeyFrom(day);
    final items = _tasks.where((t) => t.dueDateKey == key).toList()
      ..sort((a, b) {
        if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
        final p = b.priority.weight.compareTo(a.priority.weight);
        if (p != 0) return p;
        return (a.dueMinutes ?? 24 * 60).compareTo(b.dueMinutes ?? 24 * 60);
      });
    return items;
  }

  List<TaskItem> overdueTasks({DateTime? referenceDay}) {
    final ref = dateOnly(referenceDay ?? DateTime.now());
    return _tasks.where((t) => t.isOverdueOn(ref)).toList()
      ..sort((a, b) => (a.dueDateKey ?? '').compareTo(b.dueDateKey ?? ''));
  }

  bool hasOpenTaskOnDate(DateTime day) {
    final key = dateKeyFrom(day);
    return _tasks.any((t) => !t.isCompleted && t.dueDateKey == key);
  }

  List<DailyNote> notesOnDate(DateTime day) {
    final key = dateKeyFrom(day);
    return _notes.where((n) => n.dateKey == key).toList();
  }

  bool hasNoteOnDate(DateTime day) {
    final key = dateKeyFrom(day);
    return _notes.any((n) => n.dateKey == key);
  }

  List<DailyNote> searchNotes(
    String query, {
    NoteMood? mood,
    String? tag,
  }) {
    final q = query.trim().toLowerCase();
    return _notes.where((n) {
      if (mood != null && n.mood != mood) return false;
      if (tag != null && n.tag.toLowerCase() != tag.toLowerCase()) return false;
      if (q.isEmpty) return true;
      return n.title.toLowerCase().contains(q) ||
          n.content.toLowerCase().contains(q) ||
          n.tag.toLowerCase().contains(q);
    }).toList();
  }
}
