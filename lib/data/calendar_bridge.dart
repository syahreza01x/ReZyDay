import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/agenda_models.dart';

/// Bridge to Android's native `CalendarContract` provider for two-way
/// read & write sync with the user's Google Calendar accounts on device.
class CalendarBridge {
  CalendarBridge({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(_channelName);

  static const _channelName = 'rezyday/calendar';
  final MethodChannel _channel;

  bool get isSupported => !kIsWeb && Platform.isAndroid;

  Future<bool> hasPermission() async {
    if (!isSupported) return false;
    try {
      final result = await _channel.invokeMethod<bool>('hasCalendarPermission');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermission() async {
    if (!isSupported) return false;
    try {
      final result =
          await _channel.invokeMethod<bool>('requestCalendarPermission');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<List<CalendarAccount>> getCalendars() async {
    if (!isSupported) return const [];
    final raw = await _channel.invokeMethod<List<dynamic>>('getCalendars');
    if (raw == null) return const [];
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map(CalendarAccount.fromDeviceMap)
        .where((c) => c.id.isNotEmpty)
        .toList();
  }

  Future<List<AgendaEvent>> getEvents({
    required DateTime start,
    required DateTime end,
    List<String>? calendarIds,
  }) async {
    if (!isSupported) return const [];
    final raw = await _channel.invokeMethod<List<dynamic>>('getEvents', {
      'startMs': start.millisecondsSinceEpoch,
      'endMs': end.millisecondsSinceEpoch,
      if (calendarIds != null) 'calendarIds': calendarIds,
    });
    if (raw == null) return const [];
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map(AgendaEvent.fromDeviceMap)
        .where((e) => (e.deviceEventId ?? '').isNotEmpty)
        .toList();
  }

  Future<String> createEvent(AgendaEvent event) async {
    if (!isSupported) {
      throw UnsupportedError('Google Calendar native hanya tersedia di Android.');
    }
    final result = await _channel.invokeMethod<String>('createEvent', {
      'calendarId': event.calendarId,
      'title': event.title,
      'description': event.description,
      'location': event.location,
      'startAtMs': event.deviceStartAtMs,
      'endAtMs': event.deviceEndAtMs,
      'isAllDay': event.isAllDay,
      'rrule': event.rrule,
      'reminderMinutes': event.reminderMinutes,
    });
    if (result == null || result.isEmpty) {
      throw StateError('Gagal mendapatkan ID jadwal baru dari kalender.');
    }
    return result;
  }

  Future<bool> updateEvent(AgendaEvent event) async {
    if (!isSupported || event.deviceEventId == null) return false;
    final result = await _channel.invokeMethod<bool>('updateEvent', {
      'eventId': event.deviceEventId,
      'calendarId': event.calendarId,
      'title': event.title,
      'description': event.description,
      'location': event.location,
      'startAtMs': event.deviceStartAtMs,
      'endAtMs': event.deviceEndAtMs,
      'isAllDay': event.isAllDay,
      'rrule': event.rrule,
      'reminderMinutes': event.reminderMinutes,
    });
    return result ?? false;
  }

  Future<bool> deleteEvent(String deviceEventId) async {
    if (!isSupported) return false;
    final result = await _channel.invokeMethod<bool>('deleteEvent', {
      'eventId': deviceEventId,
    });
    return result ?? false;
  }

  Future<void> requestSync() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('requestSync');
    } catch (_) {}
  }

  /// Returns whether Android master Auto-Sync and calendar Auto-Sync are active.
  Future<({bool masterAutoSync, bool calendarAutoSync})> getSyncStatus() async {
    if (!isSupported) {
      return (masterAutoSync: true, calendarAutoSync: true);
    }
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'getSyncStatus',
      );
      return (
        masterAutoSync: (raw?['masterAutoSync'] as bool?) ?? true,
        calendarAutoSync: (raw?['calendarAutoSync'] as bool?) ?? true,
      );
    } catch (_) {
      return (masterAutoSync: true, calendarAutoSync: true);
    }
  }
}
