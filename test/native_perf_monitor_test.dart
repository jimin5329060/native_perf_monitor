import 'package:flutter_test/flutter_test.dart';
import 'package:native_perf_monitor/native_perf_monitor_platform_interface.dart';
import 'package:native_perf_monitor/native_perf_monitor_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockNativePerfMonitorPlatform
    with MockPlatformInterfaceMixin
    implements NativePerfMonitorPlatform {

  @override
  Stream<dynamic> events() => const Stream.empty();

  @override
  Future<String?> simulateJank({
    int ms = 80,
    int times = 1,
    int intervalMs = 300,
  }) async => 'blocked ${ms}ms x $times';
}

void main() {
  final NativePerfMonitorPlatform initialPlatform =
      NativePerfMonitorPlatform.instance;

  test('$MethodChannelNativePerfMonitor is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelNativePerfMonitor>());
  });
}
