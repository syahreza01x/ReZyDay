import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridge for Android Quick Settings Tile ("Catat Agenda") launch signals.
class QuickAddBridge {
  QuickAddBridge({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(_channelName);

  static const _channelName = 'rezyday/quick_add';
  final MethodChannel _channel;

  bool get isSupported => !kIsWeb && Platform.isAndroid;

  void setListener(VoidCallback onQuickAdd) {
    if (!isSupported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onQuickAddRequested') {
        onQuickAdd();
      }
    });
  }

  void clearListener() {
    if (!isSupported) return;
    _channel.setMethodCallHandler(null);
  }

  Future<bool> consumePendingQuickAdd() async {
    if (!isSupported) return false;
    try {
      return await _channel.invokeMethod<bool>('consumePendingQuickAdd') ??
          false;
    } catch (_) {
      return false;
    }
  }
}
