## 0.1.0

### Added

- `FlutterBarcodeScan.scan({ScanOptions options})`: returns `null` when the
  user cancels and throws a `PlatformException` (see `ScanErrorCode`) when the
  scanner cannot run.
- `FlutterBarcodeScan.scanStream({ScanOptions options})`: continuous scanning
  that opens the scanner on listen, completes when the scanner is closed and
  reports errors.
- `ScanOptions` (line color, cancel text, flash button, scan mode) with
  `copyWith`, equality and `ScanOptions.hexFromColor`.
- `ScanErrorCode` constants and `FlutterBarcodeScan.cancelValue` (`'-1'`).
- Platform interface (`FlutterScanBarcodePlatform`, importable from
  `package:flutter_scan_barcode/flutter_scan_barcode_platform_interface.dart`)
  so apps can fake the scanner in tests.
- Main library `package:flutter_scan_barcode/flutter_scan_barcode.dart`. The
  old `flutter_barcode_scan.dart` import still works.
- iOS: Swift Package Manager support and a bundled privacy manifest.
- Dartdoc for the public API, unit tests and a rewritten example app.

### Fixed

- Android: the plugin no longer uses the removed v1 embedding
  (`PluginRegistry.Registrar`) and compiles with current Flutter versions.
- Android: no longer crashes in apps whose activity is a
  `FlutterFragmentActivity`.
- Android: every method call now gets a reply. Errors and unknown methods
  used to leave the `Future` pending forever.
- Android: fixed crashes when a continuous scan result arrived with no stream
  listener, on a second activity result, and on an invalid `lineColor`.
- Android: the cancel button no longer sends `-1` to the continuous stream
  during single scans; closing a continuous scanner with the back button now
  sends `-1`.
- Android: denied camera permission now returns `PERMISSION_DENIED` (`-1` in
  the original API) instead of looking like a cancel only by accident.
- Android: the scanner controls are no longer drawn under the system bars on
  Android 15+ (edge-to-edge).
- Android: the library manifest no longer forces `largeHeap` and a theme onto
  the host application, no longer requires a camera on Google Play, and drops
  the obsolete `FLASHLIGHT` permission.
- iOS: fixed a crash at app startup with the UIScene lifecycle (default in new
  Flutter apps); the presenting view controller is now looked up when a scan
  starts.
- iOS: fixed crashes when a method call had no arguments and when a continuous
  result arrived with no stream listener.
- iOS: the `Future` now completes when camera permission is denied or no
  camera is available (it used to hang behind an alert).
- iOS: a single scan can no longer complete twice; continuous scans no longer
  emit the same code on every camera frame.
- iOS: UPC-A codes are now returned as 12 digits (iOS reports them as EAN-13
  with a leading `0`), matching Android. The old rule that removed the leading
  `0` from any 12 digit code (and so changed Code 128/ITF values) was removed.
- iOS: the controls now respect the safe area; replaced deprecated APIs.

### Changed

- Android: Java 17, `compileSdk` 36, AGP 8.11, `namespace` set in Gradle,
  updated AndroidX/Material dependencies. Removed the unused
  `flutter_plugin_android_lifecycle` dependency.
- iOS: minimum deployment target is now iOS 13.0.
- Minimum Flutter version is now 3.27 (Dart 3.6).
- `pubspec.yaml`: fixed `homepage`, added `repository`, `issue_tracker` and
  `topics`.

## 0.0.1

- Initial release
