import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'native_perf_monitor_platform_interface.dart';

/// An implementation of [NativePerfMonitorPlatform] that uses method channels.
class MethodChannelNativePerfMonitor extends NativePerfMonitorPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel('native_perf_monitor');
  late final Stream<dynamic> _events = const EventChannel(
    'native_perf_monitor/events',
  ).receiveBroadcastStream();

  @override
  Stream<dynamic> events() => _events;

  @override
  Future<String?> simulateJank({
    int ms = 80,
    int times = 1,
    int intervalMs = 300,
  }) {
    return methodChannel.invokeMethod<String>('simulateJank', {
      'ms': ms,
      'times': times,
      'intervalMs': intervalMs,
    });
  }
}
