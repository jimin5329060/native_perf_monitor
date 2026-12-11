## 1.1.0 - 2026-12-11

* Added HarmonyOS (OpenHarmony) support. Frame sampling now uses
  `displaySync` (`@ohos.graphics.displaySync`), the platform equivalent of
  Android's `Choreographer` and iOS's `CADisplayLink`.
* The event payload, the `2x` frame-budget threshold, and the 500 ms gap
  cutoff are identical across Android, iOS and HarmonyOS.
* `simulateJank` blocks the ArkTS UI thread, mirroring the Android/iOS
  behaviour, so the same demo and tests work unchanged.
* Lowered the SDK constraint to `>=3.41.0` / Dart `^3.11.0` so the plugin can
  be built with the Flutter OH fork (3.41.9+ohos).

## 1.0.0 - 2026-12-10

* Initial stable release.
* Added `events()`, a broadcast stream of native main-thread jank events with
  `gapMs`, `budgetMs`, `ratio`, and `ts` fields.
* Added `simulateJank({ms, times, intervalMs})` for reproducing jank during
  debugging and demos.
* Supported Android API 24+ and iOS 15.0+.
