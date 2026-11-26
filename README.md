<div align="center" id="top">
  <img src="https://cdn-icons-png.flaticon.com/512/5393/5393325.png" height="100" alt="flutter_scan_barcode" />

  <h1>flutter_scan_barcode</h1>

  <p>
    <a href="https://pub.dev/packages/flutter_scan_barcode"><img src="https://img.shields.io/pub/v/flutter_scan_barcode.svg" alt="pub version"></a>
    <a href="https://pub.dev/packages/flutter_scan_barcode/score"><img src="https://img.shields.io/pub/likes/flutter_scan_barcode" alt="pub likes"></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-BSD--2--Clause-blue.svg" alt="license"></a>
    <img src="https://img.shields.io/badge/platform-android%20%7C%20ios-green.svg" alt="platform: android | ios">
  </p>
</div>

A Flutter plugin to scan **barcodes and QR codes** with the device camera on
**Android** and **iOS**. It opens a native, full screen scanner and returns the
decoded value to Dart, either once (`Future`) or continuously (`Stream`).

## Table of contents

- [Features](#features)
- [Installation](#installation)
- [Platform setup](#platform-setup)
  - [Android](#android)
  - [iOS](#ios)
- [Quick start](#quick-start)
- [Usage examples](#usage-examples)
  - [Single scan](#single-scan)
  - [QR code vs barcode mode](#qr-code-vs-barcode-mode)
  - [Custom options](#custom-options)
  - [Continuous scan (stream)](#continuous-scan-stream)
  - [Handling cancel and errors](#handling-cancel-and-errors)
  - [Original (0.0.x) API](#original-00x-api)
  - [Faking the scanner in tests](#faking-the-scanner-in-tests)
- [API reference](#api-reference)
- [FAQ and troubleshooting](#faq-and-troubleshooting)
- [Migrating from 0.0.1](#migrating-from-001)
- [Contributing](#contributing)
- [License](#license)

## Features

- Scans 1D and 2D codes: QR, Data Matrix, Aztec, PDF417, EAN-8, EAN-13,
  UPC-A, UPC-E, Code 39, Code 93, Code 128, ITF and more.
- **Single scan** that returns the first code found, or `null` on cancel.
- **Continuous scan** as a `Stream` that emits every new code until the user
  closes the scanner.
- Customizable scan line color, cancel button text and flashlight button.
- Square (QR) or wide (barcode) scan window.
- Front/back camera switch and pinch to zoom (Android).
- Camera permission request handled by the plugin, with explicit error codes.
- Platform interface, so the scanner can be faked in widget tests.
- iOS: Swift Package Manager and CocoaPods support, privacy manifest included.

## Installation

Add the package to your `pubspec.yaml`:

```yaml
dependencies:
  flutter_scan_barcode: ^0.1.0
```

or run:

```sh
flutter pub add flutter_scan_barcode
```

Then import it:

```dart
import 'package:flutter_scan_barcode/flutter_scan_barcode.dart';
```

**Requirements**

| | Minimum |
| --- | --- |
| Flutter | 3.27 (Dart 3.6) |
| Android | API 21 (`minSdk 21`), Java 17 toolchain |
| iOS | 13.0 |

## Platform setup

### Android

No changes are needed in most apps. The plugin's manifest already declares:

```xml
<uses-permission android:name="android.permission.CAMERA" />
<uses-feature android:name="android.hardware.camera.any" android:required="false" />
```

and the scanner activity, which the Android build merges into your app.
The plugin asks for the camera permission at runtime when a scan starts.

Notes:

- `minSdk` must be **21 or higher** (new Flutter projects use 24, which is
  fine). If you set it by hand in `android/app/build.gradle(.kts)`:

  ```kotlin
  android {
      defaultConfig {
          minSdk = 21
      }
  }
  ```

- Detection uses Google Play services (Mobile Vision barcode API). Devices
  without Play services show the Play services error dialog.
- The camera is declared as **not required**, so Google Play does not hide
  your app from devices without a camera. Scans on such devices fail with
  `CAMERA_UNAVAILABLE`.

### iOS

1. Add a camera usage description to `ios/Runner/Info.plist`. **iOS
   terminates the app when the scanner opens without it.**

   ```xml
   <key>NSCameraUsageDescription</key>
   <string>The camera is used to scan barcodes and QR codes.</string>
   ```

2. If your app uses CocoaPods, make sure the platform in `ios/Podfile` is
   **13.0 or higher**:

   ```ruby
   platform :ios, '13.0'
   ```

   Apps that use Swift Package Manager need no extra step.

The plugin ships a privacy manifest (`PrivacyInfo.xcprivacy`); it does not
collect data or use required-reason APIs.

## Quick start

```dart
import 'package:flutter/material.dart';
import 'package:flutter_scan_barcode/flutter_scan_barcode.dart';

class ScanButton extends StatelessWidget {
  const ScanButton({super.key});

  Future<void> _scan(BuildContext context) async {
    final String? code = await FlutterBarcodeScan.scan();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(code ?? 'Scan cancelled')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () => _scan(context),
      icon: const Icon(Icons.qr_code_scanner),
      label: const Text('Scan'),
    );
  }
}
```

## Usage examples

### Single scan

`FlutterBarcodeScan.scan()` opens the scanner and completes with the first
code found, or with `null` when the user taps the cancel button or presses
back.

```dart
Future<void> scanOnce() async {
  final String? code = await FlutterBarcodeScan.scan();
  if (code == null) {
    debugPrint('The user closed the scanner');
  } else {
    debugPrint('Scanned: $code');
  }
}
```

### QR code vs barcode mode

`ScanMode` changes the shape of the scan window. Every supported symbology is
detected in every mode, so pick the shape that guides your users best.

```dart
// Square window, best for QR codes and other 2D codes.
Future<String?> scanQrCode() => FlutterBarcodeScan.scan(
      options: const ScanOptions(scanMode: ScanMode.QR),
    );

// Wide and short window, best for product barcodes (EAN, UPC, Code 128...).
Future<String?> scanProductBarcode() => FlutterBarcodeScan.scan(
      options: const ScanOptions(scanMode: ScanMode.BARCODE),
    );
```

### Custom options

```dart
Future<String?> scanWithCustomUi() {
  return FlutterBarcodeScan.scan(
    options: const ScanOptions(
      lineColor: '#FF00C853', // #RRGGBB or #AARRGGBB
      cancelButtonText: 'Close',
      showFlashIcon: true, // hidden automatically on devices without a torch
      scanMode: ScanMode.BARCODE,
    ),
  );
}
```

Use a Flutter `Color` for the scan line with `ScanOptions.hexFromColor`, and
derive variants with `copyWith`:

```dart
final brandOptions = ScanOptions(
  lineColor: ScanOptions.hexFromColor(Colors.deepPurple),
  cancelButtonText: 'Cancel',
);

Future<String?> scanBrandedQr() => FlutterBarcodeScan.scan(
      options: brandOptions.copyWith(scanMode: ScanMode.QR),
    );
```

### Continuous scan (stream)

`FlutterBarcodeScan.scanStream()` opens the scanner when you start listening
and keeps it open, emitting every new code. The stream completes when the user
closes the scanner.

```dart
StreamSubscription<String>? _subscription;
final List<String> scannedCodes = [];

void startInventoryScan() {
  _subscription = FlutterBarcodeScan.scanStream(
    options: const ScanOptions(scanMode: ScanMode.BARCODE),
  ).listen(
    (code) => scannedCodes.add(code),
    onError: (Object error) => debugPrint('Scanner failed: $error'),
    onDone: () => debugPrint('Scanner closed, ${scannedCodes.length} codes'),
  );
}

void stopListening() => _subscription?.cancel();
```

`StreamSubscription` comes from `dart:async`. Collecting every code until the
scanner closes is a one-liner:

```dart
Future<List<String>> scanMany() => FlutterBarcodeScan.scanStream().toList();
```

> Cancelling the subscription stops delivering codes, but does not close the
> native scanner screen; the user closes it with the cancel button.

### Handling cancel and errors

A cancelled scan is **not** an error: `scan()` returns `null` and
`scanStream()` completes. When the scanner cannot run, `scan()` throws (and
`scanStream()` emits) a `PlatformException` whose `code` is one of the
`ScanErrorCode` constants.

```dart
import 'package:flutter/services.dart';
import 'package:flutter_scan_barcode/flutter_scan_barcode.dart';

Future<String> scanWithErrorHandling() async {
  try {
    final code = await FlutterBarcodeScan.scan();
    return code ?? 'Cancelled';
  } on PlatformException catch (e) {
    switch (e.code) {
      case ScanErrorCode.permissionDenied:
        return 'Camera access denied. Enable it in the system settings.';
      case ScanErrorCode.cameraUnavailable:
        return 'This device has no usable camera.';
      case ScanErrorCode.alreadyActive:
        return 'A scan is already running.';
      default:
        return 'Scan failed: ${e.code} ${e.message ?? ''}';
    }
  }
}
```

### Original (0.0.x) API

The API from 0.0.1 still works unchanged. It uses positional arguments and
reports a cancelled scan with the string `'-1'` (`FlutterBarcodeScan.cancelValue`).

```dart
Future<void> legacySingleScan() async {
  final String code = await FlutterBarcodeScan.scanBarcode(
    '#ff6666', // scan line color
    'Cancel', // cancel button text
    true, // show flash icon
    ScanMode.QR,
  );
  if (code == FlutterBarcodeScan.cancelValue) {
    debugPrint('Cancelled (or camera permission denied)');
  } else {
    debugPrint('Scanned: $code');
  }
}

void legacyContinuousScan() {
  FlutterBarcodeScan.getBarcodeStreamReceiver(
    '#ff6666',
    'Cancel',
    true,
    ScanMode.BARCODE,
  )?.listen((code) {
    if (code == FlutterBarcodeScan.cancelValue) {
      debugPrint('Scanner closed');
    } else {
      debugPrint('Scanned: $code');
    }
  });
}
```

### Faking the scanner in tests

The plugin is built on a platform interface. Replace it with a fake to test
widgets that scan, without a device:

```dart
import 'package:flutter_scan_barcode/flutter_scan_barcode.dart';
import 'package:flutter_scan_barcode/flutter_scan_barcode_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class FakeScanner
    with MockPlatformInterfaceMixin
    implements FlutterScanBarcodePlatform {
  @override
  Future<String> scanBarcode(ScanOptions options) async => '4006381333931';

  @override
  Future<void> startContinuousScan(ScanOptions options) async {}

  @override
  Stream<String> get continuousScanResults => Stream.fromIterable(['a', '-1']);
}

void main() {
  setUp(() => FlutterScanBarcodePlatform.instance = FakeScanner());

  test('returns the fake code', () async {
    expect(await FlutterBarcodeScan.scan(), '4006381333931');
  });
}
```

Add `plugin_platform_interface` to your `dev_dependencies` to use
`MockPlatformInterfaceMixin`.

## API reference

### `FlutterBarcodeScan`

| Member | Returns | Description |
| --- | --- | --- |
| `scan({ScanOptions options})` | `Future<String?>` | Opens the scanner; completes with the first code, or `null` when cancelled. Throws `PlatformException` on failure. |
| `scanStream({ScanOptions options})` | `Stream<String>` | Opens the scanner on listen; emits every new code; completes when the scanner closes; emits a `PlatformException` on failure. |
| `scanBarcode(lineColor, cancelButtonText, isShowFlashIcon, scanMode)` | `Future<String>` | Original API. Returns `'-1'` on cancel, denied permission or missing camera. |
| `getBarcodeStreamReceiver(lineColor, cancelButtonText, isShowFlashIcon, scanMode)` | `Stream?` | Original continuous API. Emits codes, then `'-1'` when the scanner closes or cannot run. |
| `cancelValue` | `String` | `'-1'`, the cancel marker used by the original API. |

### `ScanOptions`

| Property | Type | Default | Description |
| --- | --- | --- | --- |
| `lineColor` | `String` | `'#ff6666'` | Scan line color, `#RRGGBB` or `#AARRGGBB`. Invalid values fall back to a default color. |
| `cancelButtonText` | `String` | `'Cancel'` | Label of the close button. Empty values fall back to `'Cancel'`. |
| `showFlashIcon` | `bool` | `true` | Shows the flashlight toggle (hidden on devices without a torch). |
| `scanMode` | `ScanMode` | `ScanMode.DEFAULT` | Shape of the scan window. |

Helpers: `ScanOptions.hexFromColor(Color)`, `copyWith(...)`, value equality.

### `ScanMode`

| Value | Scan window |
| --- | --- |
| `ScanMode.QR` | Square, for QR and other 2D codes. |
| `ScanMode.BARCODE` | Wide and short, for 1D barcodes. |
| `ScanMode.DEFAULT` | Platform default, currently the same as `QR`. |

### `ScanErrorCode`

| Constant | Code | Meaning |
| --- | --- | --- |
| `permissionDenied` | `PERMISSION_DENIED` | The user denied camera access. |
| `cameraUnavailable` | `CAMERA_UNAVAILABLE` | No camera, or the camera could not be started. |
| `alreadyActive` | `ALREADY_ACTIVE` | A single scan is already in progress. |
| `noActivity` | `NO_ACTIVITY` | No foreground Activity (Android) or view controller (iOS) to present from. |
| `invalidArguments` | `INVALID_ARGUMENTS` | The native side received invalid arguments. |
| `scanFailed` | `SCAN_FAILED` | The scanner could not be started for another reason. |

## FAQ and troubleshooting

**The app crashes on iOS as soon as the scanner opens.**
`NSCameraUsageDescription` is missing from `ios/Runner/Info.plist`. See
[iOS setup](#ios).

**I always get `PERMISSION_DENIED` (or `'-1'` with the original API).**
The user denied camera access earlier. Both platforms only show the system
prompt once; ask the user to enable the camera for your app in the system
settings.

**Nothing happens in the iOS Simulator / Android emulator.**
The iOS Simulator has no camera, so `scan()` throws `CAMERA_UNAVAILABLE`. Use
a physical device. Android emulators need a (virtual) camera and Google Play
services.

**`pod install` fails with a deployment target error.**
Set `platform :ios, '13.0'` (or higher) in `ios/Podfile`, then run
`cd ios && pod install --repo-update`.

**The Android build fails with a Java version error.**
The plugin compiles with Java 17. Use JDK 17 or newer for Gradle (Android
Studio's bundled JDK works), for example with `flutter config --jdk-dir <path>`.

**A UPC-A code has 12 digits on Android but 13 on iOS.**
Since 0.1.0 both platforms return 12 digits. iOS reports UPC-A as EAN-13 with
a leading `0`, which the plugin removes.

**The same code is emitted more than once in a continuous scan.**
A code is emitted again when it leaves and re-enters the camera view (iOS
ignores repeats of the same code within 1.5 seconds). De-duplicate in Dart if
you need unique values, for example with a `Set<String>`.

**Can I scan a code whose content is literally `-1`?**
It is indistinguishable from a cancelled scan, because the native side uses
`'-1'` as the cancel marker.

**Can I embed the camera preview inside my own widget tree?**
No. The plugin opens a native full screen scanner.

## Migrating from 0.0.1

0.1.0 is backwards compatible for Dart code: `scanBarcode` and
`getBarcodeStreamReceiver` keep their signatures and the `'-1'` contract.

Recommended changes:

| Before (0.0.1) | After (0.1.0) |
| --- | --- |
| `import 'package:flutter_scan_barcode/flutter_barcode_scan.dart';` | `import 'package:flutter_scan_barcode/flutter_scan_barcode.dart';` (the old import still works) |
| `await FlutterBarcodeScan.scanBarcode('#ff6666', 'Cancel', true, ScanMode.QR)` and compare with `'-1'` | `await FlutterBarcodeScan.scan(options: const ScanOptions(scanMode: ScanMode.QR))` and check for `null` |
| `getBarcodeStreamReceiver(...)` and watch for `'-1'` | `scanStream(...)` and use `onDone` |

Things to check when upgrading:

- **Minimum versions:** Flutter 3.27, iOS 13.0, Android `minSdk` 21, Java 17
  for the Android build.
- **iOS UPC-A values** now have 12 digits (see the FAQ). The previous rule
  that removed a leading `0` from any 12 digit value was removed, so Code 128
  or ITF values that start with `0` are now returned unchanged.
- **Errors instead of hangs:** with the original API, a denied permission or a
  missing camera now returns `'-1'`; other failures (for example starting a
  second scan while one is open) throw a `PlatformException` instead of
  never completing.
- **Android manifest:** the plugin no longer sets `android:largeHeap` or a
  theme on your `<application>`. If your app relied on that, add it to your
  own manifest.

See the [CHANGELOG](CHANGELOG.md) for the full list of changes.

## Contributing

Issues and pull requests are welcome at
[github.com/jhonathanqz/flutter_scan_barcode](https://github.com/jhonathanqz/flutter_scan_barcode/issues).

Before opening a pull request:

```sh
flutter pub get
dart format .
flutter analyze
flutter test
cd example && flutter test && flutter build apk --debug
```

Please describe the device and OS version for camera related bugs, and add a
test when you change Dart behavior.

## License

BSD 2-Clause License. See the [LICENSE](LICENSE) file.

Made with :heart: by <a href="https://github.com/jhonathanqz" target="_blank">Jhonathan Queiroz</a>

<a href="#top">Back to top</a>
