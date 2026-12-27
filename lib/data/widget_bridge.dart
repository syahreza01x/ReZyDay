import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class WidgetLaunchAction {
  const WidgetLaunchAction({this.openDateKey, this.quickAddType});

  final String? openDateKey;
  final String? quickAddType;

  bool get isEmpty =>
      (openDateKey == null || openDateKey!.isEmpty) &&
      (quickAddType == null || quickAddType!.isEmpty);
}

/// Bridge for refreshing Android Home Screen Widgets and handling widget tap
/// deep-links (`openDate`, `quickAddType`).
class WidgetBridge {
  WidgetBridge({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(_channelName);

  static const _channelName = 'rezyday/widgets';
  final MethodChannel _channel;

  bool get isSupported => !kIsWeb && Platform.isAndroid;

  void setListener(void Function(WidgetLaunchAction action) onAction) {
    if (!isSupported) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction') {
        final action = _parse(call.arguments);
        if (!action.isEmpty) {
          onAction(action);
        }
      }
    });
  }

  void clearListener() {
    if (!isSupported) return;
    _channel.setMethodCallHandler(null);
  }

  Future<WidgetLaunchAction?> consumePendingAction() async {
    if (!isSupported) return null;
    try {
      final raw = await _channel.invokeMethod<dynamic>(
        'consumePendingWidgetAction',
      );
      final action = _parse(raw);
      return action.isEmpty ? null : action;
    } catch (_) {
      return null;
    }
  }

  Future<void> refreshWidgets() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('refreshWidgets');
    } catch (_) {}
  }

  WidgetLaunchAction _parse(dynamic raw) {
    if (raw is! Map) return const WidgetLaunchAction();
    return WidgetLaunchAction(
      openDateKey: raw['openDate'] as String?,
      quickAddType: raw['quickAddType'] as String?,
    );
  }
}
