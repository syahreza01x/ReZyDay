import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/agenda_models.dart';

class AppDatabase {
  AppDatabase({this.customPath, this.customFactory});

  final String? customPath;
  final DatabaseFactory? customFactory;

  static const _dbName = 'rezyday_agenda.db';
  static const _dbVersion = 1;

  Database? _db;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    DatabaseFactory factory;
    if (customFactory != null) {
      factory = customFactory!;
    } else if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      factory = databaseFactoryFfi;
    } else {
      factory = databaseFactory;
    }

    final dbPath =
        customPath ?? p.join(await factory.getDatabasesPath(), _dbName);

    return factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: _dbVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
      ),
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE calendars (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        account_name TEXT NOT NULL DEFAULT '',
        account_type TEXT NOT NULL DEFAULT '',
        color_value INTEGER NOT NULL,
        is_writable INTEGER NOT NULL DEFAULT 0,
        is_primary INTEGER NOT NULL DEFAULT 0,
        is_google INTEGER NOT NULL DEFAULT 0,
        is_visible INTEGER NOT NULL DEFAULT 1,
        is_default_write INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE events (
        id TEXT PRIMARY KEY,
        device_event_id TEXT,
        calendar_id TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        location TEXT NOT NULL DEFAULT '',
        start_at INTEGER NOT NULL,
        end_at INTEGER NOT NULL,
        is_all_day INTEGER NOT NULL DEFAULT 0,
        rrule TEXT,
        color_value INTEGER NOT NULL,
        reminder_minutes INTEGER,
        sync_status TEXT NOT NULL DEFAULT 'localOnly',
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE tasks (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        due_date_key TEXT,
        due_minutes INTEGER,
        priority TEXT NOT NULL DEFAULT 'medium',
        is_completed INTEGER NOT NULL DEFAULT 0,
        completed_at INTEGER,
        reminder_minutes INTEGER,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE daily_notes (
        id TEXT PRIMARY KEY,
        date_key TEXT NOT NULL,
        title TEXT NOT NULL DEFAULT '',
        content TEXT NOT NULL,
        mood TEXT NOT NULL DEFAULT 'good',
        tag TEXT NOT NULL DEFAULT 'Pribadi',
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_events_start ON events (start_at ASC)',
    );
    await db.execute(
      'CREATE INDEX idx_events_device ON events (device_event_id)',
    );
    await db.execute(
      'CREATE INDEX idx_tasks_due ON tasks (is_completed, due_date_key ASC)',
    );
    await db.execute(
      'CREATE INDEX idx_notes_date ON daily_notes (date_key DESC, updated_at DESC)',
    );
  }

  // ─────────────────────────── Calendars ───────────────────────────

  Future<List<CalendarAccount>> getCalendars() async {
    final db = await database;
    final rows = await db.query(
      'calendars',
      orderBy: 'is_google DESC, is_primary DESC, name ASC',
    );
    return rows.map(CalendarAccount.fromMap).toList();
  }

  /// Replaces synced calendar metadata while preserving user visibility & default target.
  Future<void> upsertCalendars(List<CalendarAccount> incoming) async {
    final db = await database;
    await db.transaction((txn) async {
      final existingRows = await txn.query('calendars');
      final existingById = {
        for (final row in existingRows)
          row['id'] as String: CalendarAccount.fromMap(row),
      };

      final incomingIds = incoming.map((c) => c.id).toSet();
      for (final oldId in existingById.keys) {
        if (!incomingIds.contains(oldId)) {
          await txn.delete('calendars', where: 'id = ?', whereArgs: [oldId]);
        }
      }

      var hasDefault = false;
      for (final cal in incoming) {
        final prev = existingById[cal.id];
        final keepDefault = (prev?.isDefaultWrite ?? false) && cal.isWritable;
        if (keepDefault) hasDefault = true;
        final merged = cal.copyWith(
          isVisible: prev?.isVisible ?? true,
          isDefaultWrite: keepDefault,
        );
        await txn.insert(
          'calendars',
          merged.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }

      if (!hasDefault && incoming.isNotEmpty) {
        final preferred = incoming.firstWhere(
          (c) => c.isGoogle && c.isPrimary && c.isWritable,
          orElse: () => incoming.firstWhere(
            (c) => c.isGoogle && c.isWritable,
            orElse: () => incoming.firstWhere(
              (c) => c.isWritable,
              orElse: () => incoming.first,
            ),
          ),
        );
        if (preferred.isWritable) {
          await txn.update(
            'calendars',
            {'is_default_write': 1},
            where: 'id = ?',
            whereArgs: [preferred.id],
          );
        }
      }
    });
  }

  Future<void> setCalendarVisibility(String calendarId, bool visible) async {
    final db = await database;
    await db.update(
      'calendars',
      {'is_visible': visible ? 1 : 0},
      where: 'id = ?',
      whereArgs: [calendarId],
    );
  }

  Future<void> setDefaultWriteCalendar(String? calendarId) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update('calendars', {'is_default_write': 0});
      if (calendarId != null) {
        await txn.update(
          'calendars',
          {'is_default_write': 1},
          where: 'id = ?',
          whereArgs: [calendarId],
        );
      }
    });
  }

  // ─────────────────────────── Events ───────────────────────────

  Future<List<AgendaEvent>> getEvents() async {
    final db = await database;
    final rows = await db.query('events', orderBy: 'start_at ASC');
    return rows.map(AgendaEvent.fromMap).toList();
  }

  Future<List<AgendaEvent>> getPendingSyncEvents() async {
    final db = await database;
    final rows = await db.query(
      'events',
      where: 'sync_status IN (?, ?, ?)',
      whereArgs: [
        EventSyncStatus.pendingCreate.name,
        EventSyncStatus.pendingUpdate.name,
        EventSyncStatus.pendingDelete.name,
      ],
      orderBy: 'updated_at ASC',
    );
    return rows.map(AgendaEvent.fromMap).toList();
  }

  Future<void> upsertEvent(AgendaEvent event) async {
    final trimmed = event.title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Judul jadwal tidak boleh kosong.');
    }
    final db = await database;
    await db.insert(
      'events',
      event.copyWith(title: trimmed).toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteEventById(String eventId) async {
    final db = await database;
    await db.delete('events', where: 'id = ?', whereArgs: [eventId]);
  }

  /// Removes previously cached synced/dirty events belonging to accounts/calendars
  /// outside [allowedCalendarIds]. Refuses to wipe all rows when
  /// [allowedCalendarIds] is empty so transient provider glitches cannot erase data.
  Future<void> purgeSyncedEventsNotInCalendars(
    Set<String> allowedCalendarIds,
  ) async {
    if (allowedCalendarIds.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(allowedCalendarIds.length, '?').join(',');
    await db.delete(
      'events',
      where:
          'sync_status IN (?, ?) AND calendar_id NOT IN ($placeholders)',
      whereArgs: [
        EventSyncStatus.synced.name,
        EventSyncStatus.pendingUpload.name,
        ...allowedCalendarIds,
      ],
    );
  }

  /// Replaces synced Google/device events inside `[windowStart, windowEnd)`
  /// without ever touching `localOnly` or `pendingCreate`/`Update`/`Delete` changes.
  /// Also refuses to wipe cached rows if [allowDeleteMissing] is false.
  Future<void> replaceSyncedEventsInWindow({
    required DateTime windowStart,
    required DateTime windowEnd,
    required List<AgendaEvent> incoming,
    bool allowDeleteMissing = true,
  }) async {
    final db = await database;
    final startMs = windowStart.millisecondsSinceEpoch;
    final endMs = windowEnd.millisecondsSinceEpoch;

    await db.transaction((txn) async {
      // Find deviceEventIds that currently have unsynced edits/deletes.
      final pendingRows = await txn.query(
        'events',
        columns: ['device_event_id'],
        where: 'sync_status IN (?, ?) AND device_event_id IS NOT NULL',
        whereArgs: [
          EventSyncStatus.pendingUpdate.name,
          EventSyncStatus.pendingDelete.name,
        ],
      );
      final protectedDeviceIds = pendingRows
          .map((r) => r['device_event_id'] as String?)
          .whereType<String>()
          .toSet();

      if (allowDeleteMissing) {
        // Remove previous provider-backed rows inside the refreshed window.
        await txn.delete(
          'events',
          where: 'sync_status IN (?, ?) AND start_at >= ? AND start_at < ?',
          whereArgs: [
            EventSyncStatus.synced.name,
            EventSyncStatus.pendingUpload.name,
            startMs,
            endMs,
          ],
        );
      }

      final batch = txn.batch();
      for (final ev in incoming) {
        if (ev.deviceEventId != null &&
            protectedDeviceIds.contains(ev.deviceEventId)) {
          continue;
        }
        batch.insert(
          'events',
          ev.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  // ─────────────────────────── Tasks ───────────────────────────

  Future<List<TaskItem>> getTasks() async {
    final db = await database;
    final rows = await db.query(
      'tasks',
      orderBy: 'is_completed ASC, due_date_key ASC, due_minutes ASC, created_at DESC',
    );
    return rows.map(TaskItem.fromMap).toList();
  }

  Future<void> upsertTask(TaskItem task) async {
    final trimmed = task.title.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Judul tugas tidak boleh kosong.');
    }
    final db = await database;
    await db.insert(
      'tasks',
      task.copyWith(title: trimmed).toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteTaskById(String taskId) async {
    final db = await database;
    await db.delete('tasks', where: 'id = ?', whereArgs: [taskId]);
  }

  // ─────────────────────────── Daily Notes ───────────────────────────

  Future<List<DailyNote>> getNotes() async {
    final db = await database;
    final rows = await db.query(
      'daily_notes',
      orderBy: 'date_key DESC, updated_at DESC',
    );
    return rows.map(DailyNote.fromMap).toList();
  }

  Future<void> upsertNote(DailyNote note) async {
    final trimmed = note.content.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Isi catatan tidak boleh kosong.');
    }
    final db = await database;
    await db.insert(
      'daily_notes',
      note.copyWith(content: trimmed, title: note.title.trim()).toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteNoteById(String noteId) async {
    final db = await database;
    await db.delete('daily_notes', where: 'id = ?', whereArgs: [noteId]);
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
