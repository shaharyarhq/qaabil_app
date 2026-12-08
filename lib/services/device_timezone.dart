import 'package:flutter/services.dart';

/// Reads the operating system's timezone, without requesting location access.
class DeviceTimezone {
  static const _channel = MethodChannel('qaabil/timezone');
  static String? current;

  static Future<void> refresh() async {
    try {
      final zone = await _channel
          .invokeMethod<String>('getTimezone')
          .timeout(const Duration(seconds: 2));
      if (zone != null && zone.isNotEmpty) current = zone;
    } catch (_) {
      // Unsupported platforms retain the server default or member's saved zone.
    }
  }
}
