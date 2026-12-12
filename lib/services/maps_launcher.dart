import 'package:flutter/services.dart';

class MapsLauncher {
  static const _channel = MethodChannel('com.cui.beat_the_scroll/maps');

  static Future<bool> openDirections({
    required double lat,
    required double lon,
    required String label,
  }) async {
    try {
      final launched = await _channel.invokeMethod<bool>('openDirections', {
        'lat': lat,
        'lon': lon,
        'label': label,
      });
      return launched ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
