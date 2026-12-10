## 1.0.0 - 2026-12-10

* Initial stable release.
* Added `events()`, a broadcast stream of native main-thread jank events with
  `gapMs`, `budgetMs`, `ratio`, and `ts` fields.
* Added `simulateJank({ms, times, intervalMs})` for reproducing jank during
  debugging and demos.
* Supported Android API 24+ and iOS 15.0+.
