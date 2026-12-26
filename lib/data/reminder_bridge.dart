import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridge to Android's native `AlarmManager` notification scheduler.
class ReminderBridge {
  ReminderBridge({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(_channelName);

  static const _channelName = 'rezyday/reminders';
  final MethodChannel _channel;

  bool get isSupported => !kIsWeb && Platform.isAndroid;

  Future<bool> hasPermission() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('hasNotificationPermission') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermission() async {
    if (!isSupported) return false;
    try {
      return await _channel
              .invokeMethod<bool>('requestNotificationPermission') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> schedule({
    required String id,
    required String title,
    required String body,
    required DateTime triggerAt,
    required String kind,
  }) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('scheduleReminder', {
        'id': id,
        'title': title,
        'body': body,
        'triggerAtMs': triggerAt.millisecondsSinceEpoch,
        'kind': kind,
      });
    } catch (_) {}
  }

  Future<void> cancel(String id) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('cancelReminder', {'id': id});
    } catch (_) {}
  }

  Future<void> cancelAll() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('cancelAllReminders');
    } catch (_) {}
  }
}
