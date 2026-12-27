import 'package:flutter_test/flutter_test.dart';
import 'package:rezyday/data/agenda_store.dart';
import 'package:rezyday/data/app_database.dart';
import 'package:rezyday/data/calendar_bridge.dart';
import 'package:rezyday/models/agenda_models.dart';
import 'package:rezyday/utils/formatters.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeCalendarBridge extends CalendarBridge {
  FakeCalendarBridge({
    this.supported = true,
    this.permission = true,
  });

  final bool supported;
  bool permission;
  bool failWrites = false;
  int _nextId = 100;

  List<CalendarAccount> deviceCalendars = [];
  List<AgendaEvent> deviceEvents = [];
  int createCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;

  @override
  bool get isSupported => supported;

  @override
  Future<bool> hasPermission() async => permission;

  @override
  Future<bool> requestPermission() async => permission;

  @override
  Future<List<CalendarAccount>> getCalendars() async =>
      List.of(deviceCalendars);

  @override
  Future<List<AgendaEvent>> getEvents({
    required DateTime start,
    required DateTime end,
    List<String>? calendarIds,
  }) async {
    return deviceEvents.where((e) {
      if (calendarIds != null && !calendarIds.contains(e.calendarId)) {
        return false;
      }
      return !e.startAt.isBefore(start) && e.startAt.isBefore(end);
    }).toList();
  }

  @override
  Future<String> createEvent(AgendaEvent event) async {
    createCalls += 1;
    if (failWrites) throw Exception('offline');
    final newId = '${_nextId++}';
    deviceEvents.add(
      event.copyWith(
        id: 'gcal_$newId',
        deviceEventId: newId,
        syncStatus: EventSyncStatus.synced,
      ),
    );
    return newId;
  }

  @override
  Future<bool> updateEvent(AgendaEvent event) async {
    updateCalls += 1;
    if (failWrites) throw Exception('offline');
    deviceEvents.removeWhere((e) => e.deviceEventId == event.deviceEventId);
    deviceEvents.add(event.copyWith(syncStatus: EventSyncStatus.synced));
    return true;
  }

  @override
  Future<bool> deleteEvent(String deviceEventId) async {
    deleteCalls += 1;
    if (failWrites) throw Exception('offline');
    deviceEvents.removeWhere((e) => e.deviceEventId == deviceEventId);
    return true;
  }

  @override
  Future<void> requestSync() async {}
}

void main() {
  sqfliteFfiInit();

  Future<AppDatabase> openTestDb() async {
    return AppDatabase(
      customPath: inMemoryDatabasePath,
      customFactory: databaseFactoryFfi,
    );
  }

  test('all-day event converts UTC midnight safely without shifting date', () {
    final startUtc = DateTime.utc(2026, 12, 26);
    final endUtc = DateTime.utc(2026, 12, 27);
    final parsed = AgendaEvent.fromDeviceMap({
      'eventId': '42',
      'calendarId': '1',
      'title': 'Libur Akhir Tahun',
      'startAtMs': startUtc.millisecondsSinceEpoch,
      'endAtMs': endUtc.millisecondsSinceEpoch,
      'isAllDay': true,
      'colorValue': 0xFF1565F0,
    });

    expect(parsed.startAt, DateTime(2026, 12, 26));
    expect(parsed.endAt, DateTime(2026, 12, 27));
    expect(parsed.occursOnDate(DateTime(2026, 12, 26)), isTrue);
    expect(parsed.occursOnDate(DateTime(2026, 12, 27)), isFalse);
    expect(parsed.deviceStartAtMs, startUtc.millisecondsSinceEpoch);
    expect(parsed.deviceEndAtMs, endUtc.millisecondsSinceEpoch);
  });

  test('upsertCalendars preserves visibility and default write preference',
      () async {
    final db = await openTestDb();
    addTearDown(db.close);

    const calA = CalendarAccount(
      id: '1',
      name: 'Utama',
      accountName: 'reza@gmail.com',
      accountType: 'com.google',
      colorValue: 0xFF1565F0,
      isWritable: true,
      isPrimary: true,
      isGoogle: true,
    );
    const calB = CalendarAccount(
      id: '2',
      name: 'Kuliah',
      accountName: 'reza@gmail.com',
      accountType: 'com.google',
      colorValue: 0xFF157A57,
      isWritable: true,
      isPrimary: false,
      isGoogle: true,
    );

    await db.upsertCalendars([calA, calB]);
    await db.setCalendarVisibility('1', false);
    await db.setDefaultWriteCalendar('2');

    // Re-sync metadata with updated name on calB.
    await db.upsertCalendars([calA, calB.copyWith(name: 'Jadwal Kuliah')]);
    final loaded = await db.getCalendars();

    final a = loaded.firstWhere((c) => c.id == '1');
    final b = loaded.firstWhere((c) => c.id == '2');
    expect(a.isVisible, isFalse);
    expect(a.isDefaultWrite, isFalse);
    expect(b.name, 'Jadwal Kuliah');
    expect(b.isDefaultWrite, isTrue);
  });

  test('replaceSyncedEventsInWindow protects localOnly and pending edits',
      () async {
    final db = await openTestDb();
    addTearDown(db.close);

    final base = DateTime(2026, 12, 26, 9, 0);
    final staleSynced = AgendaEvent(
      id: 'gcal_1',
      deviceEventId: '1',
      calendarId: '1',
      title: 'Lama',
      startAt: base,
      endAt: base.add(const Duration(hours: 1)),
      colorValue: 0xFF1565F0,
      syncStatus: EventSyncStatus.synced,
      updatedAt: base,
    );
    final localOnly = AgendaEvent(
      id: 'ev_local',
      calendarId: kLocalCalendarId,
      title: 'Catatan Privat',
      startAt: base,
      endAt: base.add(const Duration(hours: 1)),
      colorValue: 0xFFE62434,
      syncStatus: EventSyncStatus.localOnly,
      updatedAt: base,
    );
    final pendingUpdate = AgendaEvent(
      id: 'gcal_2',
      deviceEventId: '2',
      calendarId: '1',
      title: 'Edit Offline',
      startAt: base.add(const Duration(hours: 2)),
      endAt: base.add(const Duration(hours: 3)),
      colorValue: 0xFF1565F0,
      syncStatus: EventSyncStatus.pendingUpdate,
      updatedAt: base,
    );

    await db.upsertEvent(staleSynced);
    await db.upsertEvent(localOnly);
    await db.upsertEvent(pendingUpdate);

    await db.replaceSyncedEventsInWindow(
      windowStart: DateTime(2026, 12, 1),
      windowEnd: DateTime(2027, 1, 1),
      incoming: [
        AgendaEvent(
          id: 'gcal_2',
          deviceEventId: '2',
          calendarId: '1',
          title: 'Versi Server Lama',
          startAt: base.add(const Duration(hours: 2)),
          endAt: base.add(const Duration(hours: 3)),
          colorValue: 0xFF1565F0,
          syncStatus: EventSyncStatus.synced,
          updatedAt: base,
        ),
        AgendaEvent(
          id: 'gcal_3',
          deviceEventId: '3',
          calendarId: '1',
          title: 'Baru Dari Google',
          startAt: base.add(const Duration(days: 1)),
          endAt: base.add(const Duration(days: 1, hours: 1)),
          colorValue: 0xFF157A57,
          syncStatus: EventSyncStatus.synced,
          updatedAt: base,
        ),
      ],
    );

    final events = await db.getEvents();
    expect(events.map((e) => e.id).toSet(), {'ev_local', 'gcal_2', 'gcal_3'});
    expect(
      events.firstWhere((e) => e.id == 'gcal_2').title,
      'Edit Offline',
    );
  });

  test('AgendaStore filters strictly to target account and hides email names',
      () async {
    SharedPreferences.setMockInitialValues({});
    final db = await openTestDb();
    addTearDown(db.close);

    final targetCal = CalendarAccount.fromDeviceMap({
      'id': '1',
      'name': kTargetGoogleAccount,
      'accountName': kTargetGoogleAccount,
      'accountType': 'com.google',
      'colorValue': 0xFF1565F0,
      'isWritable': true,
      'isPrimary': true,
      'isGoogle': true,
    });
    final otherCal = CalendarAccount.fromDeviceMap({
      'id': '99',
      'name': 'other@gmail.com',
      'accountName': 'other@gmail.com',
      'accountType': 'com.google',
      'colorValue': 0xFF157A57,
      'isWritable': true,
      'isPrimary': true,
      'isGoogle': true,
    });

    expect(targetCal.name, 'Kalender Utama');
    expect(targetCal.name.contains('@'), isFalse);
    expect(targetCal.subtitle.contains('@'), isFalse);

    final today = dateOnly(DateTime.now());
    final bridge = FakeCalendarBridge()
      ..deviceCalendars = [targetCal, otherCal]
      ..deviceEvents = [
        AgendaEvent(
          id: 'gcal_999',
          deviceEventId: '999',
          calendarId: '99',
          title: 'Dari Email Lain',
          startAt: today.add(const Duration(hours: 8)),
          endAt: today.add(const Duration(hours: 9)),
          colorValue: 0xFF157A57,
          syncStatus: EventSyncStatus.synced,
          updatedAt: today,
        ),
      ];

    final store = AgendaStore(database: db, calendarBridge: bridge);
    addTearDown(store.dispose);
    await store.initialize();
    await store.syncCalendarsAndEvents();
    expect(store.calendars.length, 1);
    expect(store.calendars.first.id, '1');
    expect(store.events, isEmpty);

    // Simulate offline write failure -> queued as pendingCreate.
    bridge.failWrites = true;
    final created = await store.saveEvent(
      calendarId: '1',
      title: 'Presentasi Skripsi',
      startAt: today.add(const Duration(hours: 10)),
      endAt: today.add(const Duration(hours: 11)),
      colorValue: 0xFF1565F0,
    );
    expect(created.syncStatus, EventSyncStatus.pendingCreate);
    expect(store.pendingSyncCount, 1);

    // Restore connection and sync -> pushed cleanly to fake Google Calendar.
    bridge.failWrites = false;
    final err = await store.syncCalendarsAndEvents();
    expect(err, isNull);
    expect(store.pendingSyncCount, 0);
    expect(bridge.deviceEvents.any((e) => e.title == 'Presentasi Skripsi'), isTrue);
    expect(store.events.first.syncStatus, EventSyncStatus.synced);
    expect(store.eventCalendarBadge(store.events.first), isNull);

    // Dirty event from Android provider (eventStatus=NULL, dirty=1) is kept & marked pendingUpload.
    final dirtyEvent = AgendaEvent.fromDeviceMap({
      'eventId': '777',
      'calendarId': '1',
      'title': 'tes',
      'startAtMs': today.add(const Duration(hours: 12)).millisecondsSinceEpoch,
      'endAtMs': today.add(const Duration(hours: 13)).millisecondsSinceEpoch,
      'isAllDay': false,
      'colorValue': 0xFF1565F0,
      'isDirty': true,
    });
    expect(dirtyEvent.syncStatus, EventSyncStatus.pendingUpload);
    bridge.deviceEvents.add(dirtyEvent);
    await store.syncCalendarsAndEvents();
    expect(store.events.any((e) => e.title == 'tes'), isTrue);
    expect(
      store.events.firstWhere((e) => e.title == 'tes').syncStatus,
      EventSyncStatus.pendingUpload,
    );

    // Anti-wipe safeguard: empty calendar list must NOT erase existing cached events.
    final countBefore = store.events.length;
    bridge.deviceCalendars = [];
    await store.syncCalendarsAndEvents();
    expect(store.events.length, countBefore);
    expect(store.lastSyncError, isNotNull);
  });

  test('tasks and daily notes CRUD & filtering work end to end', () async {
    SharedPreferences.setMockInitialValues({});
    final db = await openTestDb();
    addTearDown(db.close);

    final store = AgendaStore(
      database: db,
      calendarBridge: FakeCalendarBridge(supported: false, permission: false),
    );
    await store.initialize();

    final today = dateOnly(DateTime.now());
    final todayKey = dateKeyFrom(today);

    final task = await store.addTask(
      title: 'Kerjakan tugas basis data',
      dueDateKey: todayKey,
      dueMinutes: 14 * 60,
      priority: TaskPriority.high,
    );
    expect(store.tasksOnDate(today).length, 1);
    expect(store.hasOpenTaskOnDate(today), isTrue);

    await store.toggleTaskCompleted(task);
    expect(store.hasOpenTaskOnDate(today), isFalse);

    await store.addNote(
      dateKey: todayKey,
      title: 'Refleksi Hari Ini',
      content: 'Berhasil menyelesaikan fitur sync kalender.',
      mood: NoteMood.great,
      tag: 'Game',
    );
    expect(store.notesOnDate(today).length, 1);
    expect(store.searchNotes('kalender').length, 1);
    expect(store.searchNotes('', tag: 'Game').length, 1);
    expect(store.searchNotes('', tag: 'Hiburan'), isEmpty);
    expect(store.searchNotes('kalender', mood: NoteMood.rough), isEmpty);
  });
}
