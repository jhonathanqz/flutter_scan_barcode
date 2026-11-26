import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'flutter_scan_barcode_platform_interface.dart';
import 'scan_error_code.dart';
import 'scan_mode.dart';
import 'scan_options.dart';

/// Provides access to the native barcode scanner.
///
/// Two families of methods are available:
///
/// * [scan] and [scanStream] (recommended): take a [ScanOptions], report a
///   cancelled scan as `null` / stream completion, and report failures such
///   as a denied camera permission as a [PlatformException] whose code is one
///   of [ScanErrorCode].
/// * [scanBarcode] and [getBarcodeStreamReceiver] (original API): positional
///   arguments, report cancellation (and permission/camera failures) with the
///   [cancelValue] string `'-1'`.
class FlutterBarcodeScan {
  /// The value returned by [scanBarcode] and emitted by
  /// [getBarcodeStreamReceiver] when the user closes the scanner.
  static const String cancelValue = FlutterScanBarcodePlatform.cancelValue;

  static FlutterScanBarcodePlatform get _platform =>
      FlutterScanBarcodePlatform.instance;

  /// Opens the scanner and completes with the first barcode found.
  ///
  /// Completes with `null` when the user closes the scanner (cancel button or
  /// system back).
  ///
  /// Throws a [PlatformException] with one of the [ScanErrorCode] codes when
  /// the scanner cannot run, for example [ScanErrorCode.permissionDenied]
  /// when camera access is denied or [ScanErrorCode.alreadyActive] when
  /// another scan is in progress.
  ///
  /// Note: a barcode whose content is literally `-1` is indistinguishable
  /// from a cancelled scan.
  static Future<String?> scan({
    ScanOptions options = const ScanOptions(),
  }) async {
    final value = await _platform.scanBarcode(options);
    return value == cancelValue ? null : value;
  }

  /// Opens the scanner in continuous mode and emits every barcode found.
  ///
  /// The scanner opens when the stream is listened to. The stream completes
  /// when the user closes the scanner, and emits a [PlatformException]
  /// (see [ScanErrorCode]) and completes when the scanner cannot run, for
  /// example when camera permission is denied.
  ///
  /// Cancelling the subscription stops delivering values, but does not close
  /// the native scanner screen; the user closes it with the cancel button.
  ///
  /// The same barcode can be emitted more than once if it leaves and
  /// re-enters the camera view.
  static Stream<String> scanStream({
    ScanOptions options = const ScanOptions(),
  }) {
    late final StreamController<String> controller;
    StreamSubscription<String>? subscription;

    void close() {
      subscription?.cancel();
      subscription = null;
      if (!controller.isClosed) {
        controller.close();
      }
    }

    void fail(Object error, StackTrace stackTrace) {
      if (!controller.isClosed) {
        controller.addError(error, stackTrace);
      }
      close();
    }

    controller = StreamController<String>(
      onListen: () {
        // Listen before opening the scanner so no value is missed.
        subscription = _platform.continuousScanResults.listen(
          (value) {
            if (value == cancelValue) {
              close();
            } else if (!controller.isClosed) {
              controller.add(value);
            }
          },
          onError: fail,
          onDone: close,
        );
        _platform.startContinuousScan(options).catchError(fail);
      },
      onCancel: () {
        final pending = subscription?.cancel();
        subscription = null;
        return pending;
      },
    );
    return controller.stream;
  }

  /// Scan with the camera until a barcode is identified, then return.
  ///
  /// Shows a scan line with [lineColor] (`#RRGGBB` or `#AARRGGBB`) over a scan
  /// window. A flash icon is displayed if [isShowFlashIcon] is true. The text
  /// of the cancel button can be customized with the [cancelButtonText]
  /// string.
  ///
  /// Returns [cancelValue] (`'-1'`) when the user cancels, and also when camera
  /// permission is denied or no camera is available. Prefer [scan], which
  /// reports these cases separately.
  static Future<String> scanBarcode(
    String lineColor,
    String cancelButtonText,
    bool isShowFlashIcon,
    ScanMode scanMode,
  ) async {
    try {
      return await _platform.scanBarcode(
        ScanOptions(
          lineColor: lineColor,
          cancelButtonText: cancelButtonText,
          showFlashIcon: isShowFlashIcon,
          scanMode: scanMode,
        ),
      );
    } on PlatformException catch (e) {
      if (e.code == ScanErrorCode.permissionDenied ||
          e.code == ScanErrorCode.cameraUnavailable) {
        return cancelValue;
      }
      rethrow;
    }
  }

  /// Returns a continuous stream of barcode scans until the user cancels the
  /// operation.
  ///
  /// Shows a scan line with [lineColor] over a scan window. A flash icon is
  /// displayed if [isShowFlashIcon] is true. The text of the cancel button can
  /// be customized with the [cancelButtonText] string. Returns a broadcast
  /// stream of detected barcode strings; [cancelValue] (`'-1'`) is emitted
  /// when the scanner is closed or cannot run.
  ///
  /// Prefer [scanStream], which completes on cancel and reports errors.
  static Stream? getBarcodeStreamReceiver(
    String lineColor,
    String cancelButtonText,
    bool isShowFlashIcon,
    ScanMode scanMode,
  ) {
    final options = ScanOptions(
      lineColor: lineColor,
      cancelButtonText: cancelButtonText,
      showFlashIcon: isShowFlashIcon,
      scanMode: scanMode,
    );
    _platform.startContinuousScan(options).catchError((Object error) {
      debugPrint('flutter_scan_barcode: unable to start scanner: $error');
    });
    return _platform.continuousScanResults.transform(
      StreamTransformer<String, String>.fromHandlers(
        handleError: (error, stackTrace, sink) {
          // Keep the original contract: failures look like a cancelled scan.
          if (error is PlatformException) {
            sink.add(cancelValue);
          } else {
            sink.addError(error, stackTrace);
          }
        },
      ),
    );
  }
}
