import 'package:flutter/services.dart';

class FocusNotificationService {
  static const _channel =
      MethodChannel('com.cui.beat_the_scroll/focus_notifications');

  Future<void> requestPermission() async {
    try {
      await _channel.invokeMethod<void>('requestPermission');
    } catch (_) {}
  }

  Future<bool> isScreenLockedOrOff() async {
    try {
      final result =
          await _channel.invokeMethod<bool>('isScreenLockedOrOff');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> showRunningLocked({
    required String subjectTag,
    required int remainingSeconds,
    required int durationMinutes,
  }) async {
    try {
      await _channel.invokeMethod<void>('showRunningLocked', {
        'subjectTag': subjectTag,
        'remainingSeconds': remainingSeconds,
        'durationMinutes': durationMinutes,
      });
    } catch (_) {}
  }

  Future<void> showPausedAppSwitch({
    required String subjectTag,
    required String remainingClock,
  }) async {
    try {
      await _channel.invokeMethod<void>('showPausedAppSwitch', {
        'subjectTag': subjectTag,
        'remainingClock': remainingClock,
      });
    } catch (_) {}
  }

  Future<void> cancelAll() async {
    try {
      await _channel.invokeMethod<void>('cancelAll');
    } catch (_) {}
  }

  Future<void> setKeepScreenOn(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setKeepScreenOn', {
        'enabled': enabled,
      });
    } catch (_) {}
  }
}
