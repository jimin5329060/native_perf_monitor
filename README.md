# native_perf_monitor

A Flutter plugin that reports main-thread jank from native Android and iOS code to Dart as a stream of frame-gap events.

It measures the interval between consecutive vsync callbacks on the UI thread and emits an event when the gap reaches twice the current frame budget - a simple, platform-level signal that at least one frame was missed.

## Features

- Native frame sampling: `Choreographer` on Android, `CADisplayLink` on iOS.
- Frame budget derived from the real refresh rate (120 Hz -> 8.33 ms, 60 Hz -> 16.67 ms).
- Stream-based API: subscribing starts monitoring, cancelling stops it.
- A `simulateJank` helper to produce a reproducible stall for verifying the pipeline.

## Supported platforms

| Platform | Minimum version |
| --- | --- |
| Android | API 24 |
| iOS | 15.0 |

## Installation

```bash
flutter pub add native_perf_monitor
```

## Usage

### Listen for jank events

```dart
import 'package:native_perf_monitor/native_perf_monitor.dart';

final monitor = NativePerfMonitor();

final subscription = monitor.events().listen((event) {
  final map = event as Map;
  final gapMs = (map['gapMs'] as num).toDouble();
  final ratio = (map['ratio'] as num).toDouble();
  print('jank: ${gapMs.toStringAsFixed(1)}ms, ${ratio.toStringAsFixed(1)}x budget');
});

// Later, stop monitoring and release the native callback.
await subscription.cancel();
```

Each event is a `Map<String, dynamic>` with these keys:

| Key | Type | Meaning |
| --- | --- | --- |
| `gapMs` | `double` | Interval between two consecutive vsync timestamps. |
| `budgetMs` | `double` | Current frame budget from the display refresh rate. |
| `ratio` | `double` | `gapMs / budgetMs`. Events are emitted when this is at least `2.0`. |
| `ts` | `int` | Event timestamp in milliseconds since the Unix epoch. |

Gaps longer than 500 ms are ignored on both platforms to avoid false positives after app resume or long background pauses.

### Verify the pipeline with simulated jank

```dart
await monitor.simulateJank(
  ms: 80,
  times: 5,
  intervalMs: 300,
);
```

`simulateJank` blocks the main thread on the native side, so jank events appear right after the call. It is intended for debugging and demos only - do not call it in production code.

## API

| Member | Description |
| --- | --- |
| `Stream<dynamic> events()` | Broadcast stream of jank events. Start listening to begin native sampling; cancel the subscription to stop it. |
| `Future<String?> simulateJank({int ms = 80, int times = 1, int intervalMs = 300})` | Reproducibly block the main thread and return a short acknowledgement. Debug only. |

## Example

See [`example/lib/main.dart`](https://github.com/jimin5329060/native_perf_monitor/blob/main/example/lib/main.dart) for a complete app that lists incoming jank events and triggers simulated stalls.

## License

BSD-3-Clause. See [LICENSE](LICENSE).

