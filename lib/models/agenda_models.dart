import 'package:flutter/material.dart';

/// Persona visual presets matching ReZyLife:
/// - [tatsumi]: Persona 3 Reload (S.E.E.S. Light)
/// - [shibuya]: Persona 5 Royal (Phantom Dark)
enum PersonaThemePreset {
  tatsumi,
  shibuya,
}

enum EventSyncStatus {
  synced,
  pendingUpload,
  pendingCreate,
  pendingUpdate,
  pendingDelete,
  localOnly;

  static EventSyncStatus fromName(String? value) {
    for (final s in values) {
      if (s.name == value) return s;
    }
    return EventSyncStatus.localOnly;
  }

  /// True when ReZyDay still has an unpushed write against Android CalendarProvider.
  bool get needsPushToDevice =>
      this == EventSyncStatus.pendingCreate ||
      this == EventSyncStatus.pendingUpdate ||
      this == EventSyncStatus.pendingDelete;

  /// True when the event is waiting to finish syncing to Google Calendar cloud.
  bool get needsSync =>
      this == EventSyncStatus.pendingUpload || needsPushToDevice;

  String get label {
    switch (this) {
      case EventSyncStatus.synced:
        return 'Tersinkron';
      case EventSyncStatus.pendingUpload:
        return 'Menunggu upload';
      case EventSyncStatus.pendingCreate:
      case EventSyncStatus.pendingUpdate:
      case EventSyncStatus.pendingDelete:
        return 'Menunggu sync';
      case EventSyncStatus.localOnly:
        return 'Lokal';
    }
  }
}

enum RecurrenceRule {
  none(null, 'Sekali saja'),
  daily('FREQ=DAILY', 'Setiap hari'),
  weekly('FREQ=WEEKLY', 'Setiap minggu'),
  monthly('FREQ=MONTHLY', 'Setiap bulan');

  const RecurrenceRule(this.rrule, this.label);

  final String? rrule;
  final String label;

  static RecurrenceRule fromRrule(String? raw) {
    if (raw == null || raw.trim().isEmpty) return RecurrenceRule.none;
    final upper = raw.toUpperCase();
    if (upper.contains('FREQ=DAILY')) return RecurrenceRule.daily;
    if (upper.contains('FREQ=WEEKLY')) return RecurrenceRule.weekly;
    if (upper.contains('FREQ=MONTHLY')) return RecurrenceRule.monthly;
    return RecurrenceRule.none;
  }
}

enum TaskPriority {
  low('Rendah', 0),
  medium('Sedang', 1),
  high('Penting', 2);

  const TaskPriority(this.label, this.weight);

  final String label;
  final int weight;

  static TaskPriority fromName(String? raw) {
    for (final p in values) {
      if (p.name == raw) return p;
    }
    return TaskPriority.medium;
  }
}

enum NoteMood {
  great('Mantap', Icons.wb_sunny_rounded, Color(0xFF157A57)),
  good('Tenang', Icons.sentiment_satisfied_rounded, Color(0xFF1565F0)),
  neutral('Biasa', Icons.remove_circle_outline_rounded, Color(0xFF64748B)),
  tired('Capek', Icons.nights_stay_rounded, Color(0xFF7C3AED)),
  rough('Berat', Icons.bolt_rounded, Color(0xFFC93B3B));

  const NoteMood(this.label, this.icon, this.accentColor);

  final String label;
  final IconData icon;
  final Color accentColor;

  static NoteMood fromName(String? raw) {
    for (final m in values) {
      if (m.name == raw) return m;
    }
    return NoteMood.good;
  }
}

const List<String> kQuickNoteTags = [
  'Harian',
  'Game',
  'Hiburan',
  'Kuliah',
  'Kerja',
  'Olahraga',
  'Nongkrong',
  'Pribadi',
  'Ide',
];

class ReminderOption {
  const ReminderOption(this.minutes, this.label);

  final int? minutes;
  final String label;
}

const List<ReminderOption> kReminderOptions = [
  ReminderOption(null, 'Tanpa pengingat'),
  ReminderOption(0, 'Tepat waktu'),
  ReminderOption(10, '10 menit sebelum'),
  ReminderOption(30, '30 menit sebelum'),
  ReminderOption(60, '1 jam sebelum'),
  ReminderOption(1440, '1 hari sebelum'),
];

const List<int> kEventColorPalette = [
  0xFF1565F0, // S.E.E.S. Cerulean
  0xFFE62434, // Phantom Crimson
  0xFF157A57, // Emerald
  0xFFD97706, // Amber
  0xFF6D28D9, // Royal Violet
  0xFF0E7490, // Teal
];

const String kLocalCalendarId = 'local';
const String kTargetGoogleAccount = 'kevinilhamsyahreza01@gmail.com';

String sanitizeCalendarName(String raw, {required bool isPrimary, required bool isGoogle}) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.contains('@')) {
    if (isPrimary) return 'Kalender Utama';
    return isGoogle ? 'Google Calendar' : 'Kalender';
  }
  return trimmed;
}

class CalendarAccount {
  const CalendarAccount({
    required this.id,
    required this.name,
    required this.accountName,
    required this.accountType,
    required this.colorValue,
    required this.isWritable,
    required this.isPrimary,
    required this.isGoogle,
    this.isVisible = true,
    this.isDefaultWrite = false,
  });

  final String id;
  final String name;
  final String accountName;
  final String accountType;
  final int colorValue;
  final bool isWritable;
  final bool isPrimary;
  final bool isGoogle;
  final bool isVisible;
  final bool isDefaultWrite;

  Color get color => Color(colorValue);

  String get subtitle {
    if (isGoogle) {
      return isPrimary ? 'Google Calendar · Utama' : 'Google Calendar';
    }
    return 'Kalender lokal';
  }

  CalendarAccount copyWith({
    String? name,
    String? accountName,
    String? accountType,
    int? colorValue,
    bool? isWritable,
    bool? isPrimary,
    bool? isGoogle,
    bool? isVisible,
    bool? isDefaultWrite,
  }) {
    return CalendarAccount(
      id: id,
      name: name ?? this.name,
      accountName: accountName ?? this.accountName,
      accountType: accountType ?? this.accountType,
      colorValue: colorValue ?? this.colorValue,
      isWritable: isWritable ?? this.isWritable,
      isPrimary: isPrimary ?? this.isPrimary,
      isGoogle: isGoogle ?? this.isGoogle,
      isVisible: isVisible ?? this.isVisible,
      isDefaultWrite: isDefaultWrite ?? this.isDefaultWrite,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'account_name': accountName,
        'account_type': accountType,
        'color_value': colorValue,
        'is_writable': isWritable ? 1 : 0,
        'is_primary': isPrimary ? 1 : 0,
        'is_google': isGoogle ? 1 : 0,
        'is_visible': isVisible ? 1 : 0,
        'is_default_write': isDefaultWrite ? 1 : 0,
      };

  factory CalendarAccount.fromMap(Map<String, Object?> map) {
    final isPrimary = ((map['is_primary'] as int?) ?? 0) == 1;
    final isGoogle = ((map['is_google'] as int?) ?? 0) == 1;
    return CalendarAccount(
      id: map['id'] as String,
      name: sanitizeCalendarName(
        (map['name'] as String?) ?? '',
        isPrimary: isPrimary,
        isGoogle: isGoogle,
      ),
      accountName: (map['account_name'] as String?) ?? '',
      accountType: (map['account_type'] as String?) ?? '',
      colorValue: (map['color_value'] as int?) ?? 0xFF1565F0,
      isWritable: ((map['is_writable'] as int?) ?? 0) == 1,
      isPrimary: isPrimary,
      isGoogle: isGoogle,
      isVisible: ((map['is_visible'] as int?) ?? 1) == 1,
      isDefaultWrite: ((map['is_default_write'] as int?) ?? 0) == 1,
    );
  }

  factory CalendarAccount.fromDeviceMap(Map<dynamic, dynamic> map) {
    final isPrimary = (map['isPrimary'] as bool?) ?? false;
    final isGoogle = (map['isGoogle'] as bool?) ?? false;
    return CalendarAccount(
      id: map['id']?.toString() ?? '',
      name: sanitizeCalendarName(
        (map['name'] as String?) ?? '',
        isPrimary: isPrimary,
        isGoogle: isGoogle,
      ),
      accountName: (map['accountName'] as String?) ?? '',
      accountType: (map['accountType'] as String?) ?? '',
      colorValue: (map['colorValue'] as num?)?.toInt() ?? 0xFF1565F0,
      isWritable: (map['isWritable'] as bool?) ?? false,
      isPrimary: isPrimary,
      isGoogle: isGoogle,
    );
  }
}

class AgendaEvent {
  const AgendaEvent({
    required this.id,
    this.deviceEventId,
    required this.calendarId,
    required this.title,
    this.description = '',
    this.location = '',
    required this.startAt,
    required this.endAt,
    this.isAllDay = false,
    this.rrule,
    required this.colorValue,
    this.reminderMinutes,
    this.syncStatus = EventSyncStatus.localOnly,
    required this.updatedAt,
  });

  final String id;
  final String? deviceEventId;
  final String calendarId;
  final String title;
  final String description;
  final String location;
  final DateTime startAt;
  final DateTime endAt;
  final bool isAllDay;
  final String? rrule;
  final int colorValue;
  final int? reminderMinutes;
  final EventSyncStatus syncStatus;
  final DateTime updatedAt;

  Color get color => Color(colorValue);
  bool get isLocal => calendarId == kLocalCalendarId;
  bool get isRecurring => rrule != null && rrule!.trim().isNotEmpty;
  int get durationMinutes => endAt.difference(startAt).inMinutes.clamp(15, 60 * 24 * 30);

  /// Milliseconds to pass to Android CalendarContract (`ALL_DAY` uses UTC midnight).
  int get deviceStartAtMs {
    if (isAllDay) {
      return DateTime.utc(startAt.year, startAt.month, startAt.day)
          .millisecondsSinceEpoch;
    }
    return startAt.millisecondsSinceEpoch;
  }

  /// Exclusive end milliseconds to pass to Android CalendarContract.
  int get deviceEndAtMs {
    if (isAllDay) {
      final startUtc = DateTime.utc(startAt.year, startAt.month, startAt.day);
      final rawEndUtc = DateTime.utc(endAt.year, endAt.month, endAt.day);
      final endUtc = rawEndUtc.isAfter(startUtc)
          ? rawEndUtc
          : startUtc.add(const Duration(days: 1));
      return endUtc.millisecondsSinceEpoch;
    }
    if (endAt.isAfter(startAt)) {
      return endAt.millisecondsSinceEpoch;
    }
    return startAt.add(const Duration(minutes: 60)).millisecondsSinceEpoch;
  }

  /// Returns true when this event overlaps calendar day [day].
  bool occursOnDate(DateTime day) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));

    if (isAllDay) {
      final s = DateTime(startAt.year, startAt.month, startAt.day);
      final eRaw = DateTime(endAt.year, endAt.month, endAt.day);
      final e = eRaw.isAfter(s) ? eRaw : s.add(const Duration(days: 1));
      return !dayStart.isBefore(s) && dayStart.isBefore(e);
    }

    final effectiveEnd = endAt.isAfter(startAt)
        ? endAt
        : startAt.add(const Duration(minutes: 1));
    return startAt.isBefore(dayEnd) && effectiveEnd.isAfter(dayStart);
  }

  AgendaEvent copyWith({
    String? id,
    String? deviceEventId,
    bool clearDeviceEventId = false,
    String? calendarId,
    String? title,
    String? description,
    String? location,
    DateTime? startAt,
    DateTime? endAt,
    bool? isAllDay,
    String? rrule,
    bool clearRrule = false,
    int? colorValue,
    int? reminderMinutes,
    bool clearReminder = false,
    EventSyncStatus? syncStatus,
    DateTime? updatedAt,
  }) {
    return AgendaEvent(
      id: id ?? this.id,
      deviceEventId:
          clearDeviceEventId ? null : (deviceEventId ?? this.deviceEventId),
      calendarId: calendarId ?? this.calendarId,
      title: title ?? this.title,
      description: description ?? this.description,
      location: location ?? this.location,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      isAllDay: isAllDay ?? this.isAllDay,
      rrule: clearRrule ? null : (rrule ?? this.rrule),
      colorValue: colorValue ?? this.colorValue,
      reminderMinutes:
          clearReminder ? null : (reminderMinutes ?? this.reminderMinutes),
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'device_event_id': deviceEventId,
        'calendar_id': calendarId,
        'title': title,
        'description': description,
        'location': location,
        'start_at': startAt.millisecondsSinceEpoch,
        'end_at': endAt.millisecondsSinceEpoch,
        'is_all_day': isAllDay ? 1 : 0,
        'rrule': rrule,
        'color_value': colorValue,
        'reminder_minutes': reminderMinutes,
        'sync_status': syncStatus.name,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory AgendaEvent.fromMap(Map<String, Object?> map) {
    return AgendaEvent(
      id: map['id'] as String,
      deviceEventId: map['device_event_id'] as String?,
      calendarId: (map['calendar_id'] as String?) ?? kLocalCalendarId,
      title: (map['title'] as String?) ?? '(Tanpa judul)',
      description: (map['description'] as String?) ?? '',
      location: (map['location'] as String?) ?? '',
      startAt: DateTime.fromMillisecondsSinceEpoch(map['start_at'] as int),
      endAt: DateTime.fromMillisecondsSinceEpoch(map['end_at'] as int),
      isAllDay: ((map['is_all_day'] as int?) ?? 0) == 1,
      rrule: map['rrule'] as String?,
      colorValue: (map['color_value'] as int?) ?? 0xFF1565F0,
      reminderMinutes: map['reminder_minutes'] as int?,
      syncStatus: EventSyncStatus.fromName(map['sync_status'] as String?),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['updated_at'] as int?) ?? (map['start_at'] as int),
      ),
    );
  }

  factory AgendaEvent.fromDeviceMap(Map<dynamic, dynamic> map) {
    final deviceEventId = map['eventId']?.toString() ?? '';
    final calendarId = map['calendarId']?.toString() ?? kLocalCalendarId;
    final isAllDay = (map['isAllDay'] as bool?) ?? false;
    final rawStartMs = (map['startAtMs'] as num?)?.toInt() ?? 0;
    final rawEndMs = (map['endAtMs'] as num?)?.toInt() ?? rawStartMs;
    final rruleRaw = map['rrule'] as String?;
    final rrule = (rruleRaw != null && rruleRaw.trim().isNotEmpty)
        ? rruleRaw.trim()
        : null;

    final DateTime startAt;
    final DateTime endAt;
    if (isAllDay) {
      final sUtc = DateTime.fromMillisecondsSinceEpoch(rawStartMs, isUtc: true);
      final eUtc = DateTime.fromMillisecondsSinceEpoch(rawEndMs, isUtc: true);
      startAt = DateTime(sUtc.year, sUtc.month, sUtc.day);
      final candidateEnd = DateTime(eUtc.year, eUtc.month, eUtc.day);
      endAt = candidateEnd.isAfter(startAt)
          ? candidateEnd
          : startAt.add(const Duration(days: 1));
    } else {
      startAt = DateTime.fromMillisecondsSinceEpoch(rawStartMs);
      final candidateEnd = DateTime.fromMillisecondsSinceEpoch(rawEndMs);
      endAt = candidateEnd.isAfter(startAt)
          ? candidateEnd
          : startAt.add(const Duration(minutes: 60));
    }

    final id = rrule != null
        ? 'gcal_${deviceEventId}_${startAt.millisecondsSinceEpoch}'
        : 'gcal_$deviceEventId';

    final isDirty = (map['isDirty'] as bool?) ?? false;

    return AgendaEvent(
      id: id,
      deviceEventId: deviceEventId,
      calendarId: calendarId,
      title: ((map['title'] as String?) ?? '').trim().isEmpty
          ? '(Tanpa judul)'
          : (map['title'] as String).trim(),
      description: (map['description'] as String?) ?? '',
      location: (map['location'] as String?) ?? '',
      startAt: startAt,
      endAt: endAt,
      isAllDay: isAllDay,
      rrule: rrule,
      colorValue: (map['colorValue'] as num?)?.toInt() ?? 0xFF1565F0,
      reminderMinutes: (map['reminderMinutes'] as num?)?.toInt(),
      syncStatus: isDirty
          ? EventSyncStatus.pendingUpload
          : EventSyncStatus.synced,
      updatedAt: DateTime.now(),
    );
  }
}

class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    this.notes = '',
    this.dueDateKey,
    this.dueMinutes,
    this.priority = TaskPriority.medium,
    this.isCompleted = false,
    this.completedAt,
    this.reminderMinutes,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String notes;
  final String? dueDateKey;
  final int? dueMinutes;
  final TaskPriority priority;
  final bool isCompleted;
  final DateTime? completedAt;
  final int? reminderMinutes;
  final DateTime createdAt;

  DateTime? get dueDateTime {
    if (dueDateKey == null || dueDateKey!.isEmpty) return null;
    final parts = dueDateKey!.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    final mins = dueMinutes ?? 9 * 60;
    return DateTime(y, m, d, mins ~/ 60, mins % 60);
  }

  bool isOverdueOn(DateTime referenceDay) {
    if (isCompleted || dueDateKey == null || dueDateKey!.isEmpty) return false;
    final todayKey = _toKey(referenceDay);
    return dueDateKey!.compareTo(todayKey) < 0;
  }

  static String _toKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  TaskItem copyWith({
    String? title,
    String? notes,
    String? dueDateKey,
    bool clearDueDate = false,
    int? dueMinutes,
    bool clearDueMinutes = false,
    TaskPriority? priority,
    bool? isCompleted,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    int? reminderMinutes,
    bool clearReminder = false,
  }) {
    return TaskItem(
      id: id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      dueDateKey: clearDueDate ? null : (dueDateKey ?? this.dueDateKey),
      dueMinutes: clearDueMinutes ? null : (dueMinutes ?? this.dueMinutes),
      priority: priority ?? this.priority,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt:
          clearCompletedAt ? null : (completedAt ?? this.completedAt),
      reminderMinutes:
          clearReminder ? null : (reminderMinutes ?? this.reminderMinutes),
      createdAt: createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'notes': notes,
        'due_date_key': dueDateKey,
        'due_minutes': dueMinutes,
        'priority': priority.name,
        'is_completed': isCompleted ? 1 : 0,
        'completed_at': completedAt?.millisecondsSinceEpoch,
        'reminder_minutes': reminderMinutes,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory TaskItem.fromMap(Map<String, Object?> map) {
    return TaskItem(
      id: map['id'] as String,
      title: (map['title'] as String?) ?? '',
      notes: (map['notes'] as String?) ?? '',
      dueDateKey: map['due_date_key'] as String?,
      dueMinutes: map['due_minutes'] as int?,
      priority: TaskPriority.fromName(map['priority'] as String?),
      isCompleted: ((map['is_completed'] as int?) ?? 0) == 1,
      completedAt: map['completed_at'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['completed_at'] as int)
          : null,
      reminderMinutes: map['reminder_minutes'] as int?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }
}

class DailyNote {
  const DailyNote({
    required this.id,
    required this.dateKey,
    this.title = '',
    required this.content,
    this.mood = NoteMood.good,
    this.tag = 'Harian',
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String dateKey;
  final String title;
  final String content;
  final NoteMood mood;
  final String tag;
  final DateTime createdAt;
  final DateTime updatedAt;

  DailyNote copyWith({
    String? dateKey,
    String? title,
    String? content,
    NoteMood? mood,
    String? tag,
    DateTime? updatedAt,
  }) {
    return DailyNote(
      id: id,
      dateKey: dateKey ?? this.dateKey,
      title: title ?? this.title,
      content: content ?? this.content,
      mood: mood ?? this.mood,
      tag: tag ?? this.tag,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'date_key': dateKey,
        'title': title,
        'content': content,
        'mood': mood.name,
        'tag': tag,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory DailyNote.fromMap(Map<String, Object?> map) {
    return DailyNote(
      id: map['id'] as String,
      dateKey: (map['date_key'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      content: (map['content'] as String?) ?? '',
      mood: NoteMood.fromName(map['mood'] as String?),
      tag: (map['tag'] as String?) ?? 'Pribadi',
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (map['updated_at'] as int?) ?? (map['created_at'] as int),
      ),
    );
  }
}
