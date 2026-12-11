# native_perf_monitor

A Flutter plugin that reports main-thread jank from native Android, iOS and HarmonyOS code to Dart as a stream of frame-gap events.

It measures the interval between consecutive vsync callbacks on the UI thread and emits an event when the gap reaches twice the current frame budget - a simple, platform-level signal that at least one frame was missed.

## Features

- Native frame sampling: `Choreographer` on Android, `CADisplayLink` on iOS, `displaySync` on HarmonyOS.
- Frame budget derived from the real refresh rate (120 Hz -> 8.33 ms, 60 Hz -> 16.67 ms).
- Stream-based API: subscribing starts monitoring, cancelling stops it.
- A `simulateJank` helper to produce a reproducible stall for verifying the pipeline.

## Supported platforms

| Platform | Minimum version | Frame clock |
| --- | --- | --- |
| Android | API 24 | `Choreographer` |
| iOS | 15.0 | `CADisplayLink` |
| HarmonyOS | API 12 (HarmonyOS 5.0) | `displaySync` |

HarmonyOS support has been verified on a HarmonyOS 7.0 (API 26) device.

## Installation

```bash
flutter pub add native_perf_monitor
```

HarmonyOS builds additionally require the Flutter OH fork - see
[HarmonyOS setup](#harmonyos-setup).

## HarmonyOS setup

HarmonyOS builds require the [Flutter OH fork](https://gitcode.com/CPF-Flutter/flutter_flutter), not the upstream Flutter SDK.

1. Clone the fork at a HarmonyOS-supported tag (`3.41.9+ohos-1.0.4` or newer):

   ```bash
   git clone --single-branch -b 3.41.9+ohos-1.0.4 \
     https://gitcode.com/CPF-Flutter/flutter_flutter.git ~/flutter-ohos
   ```

2. Export the DevEco Studio toolchain before running any `flutter` command:

   ```bash
   export TOOL_HOME=/Applications/DevEco-Studio.app/Contents
   export DEVECO_SDK_HOME=$TOOL_HOME/sdk
   export PATH=$TOOL_HOME/tools/ohpm/bin:$TOOL_HOME/tools/hvigor/bin:$TOOL_HOME/tools/node/bin:$PATH
   ```

3. Add the HarmonyOS platform to your app. Android Studio's wizard never does
   this, so run it from the project root:

   ```bash
   flutter create --platforms ohos .
   ```

4. Configure signing in DevEco Studio: open `<project>/ohos`, then
   `File -> Project Structure -> Signing Configs -> Automatically generate signature`.

5. Build and install:

   ```bash
   flutter build hap --debug
   hdc install -r build/ohos/hap/entry-default-signed.hap
   ```

> **Known pitfall** - `.flutter-plugins-dependencies` must contain a
> `plugins.ohos` entry. Running `pub get` with an upstream Flutter SDK rewrites
> the file without that key, and the next DevEco sync fails with
> `TypeError: Cannot read properties of undefined (reading 'filter')`.
> Regenerate it with the fork: `rm -f .flutter-plugins-dependencies && flutter pub get`.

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

Gaps longer than 500 ms are ignored on all platforms to avoid false positives after app resume or long background pauses.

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

