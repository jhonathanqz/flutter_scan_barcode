import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'method_channel_flutter_scan_barcode.dart';
import 'scan_options.dart';

/// The interface that platform implementations of `flutter_scan_barcode`
/// must extend.
///
/// Platform implementations should extend this class rather than implement
/// it, so that new methods added here do not break them.
abstract class FlutterScanBarcodePlatform extends PlatformInterface {
  /// Constructs a FlutterScanBarcodePlatform.
  FlutterScanBarcodePlatform() : super(token: _token);

  static final Object _token = Object();

  static FlutterScanBarcodePlatform _instance =
      MethodChannelFlutterScanBarcode();

  /// The value native code returns / emits when the scanner is closed
  /// without a result.
  static const String cancelValue = '-1';

  /// The default instance of [FlutterScanBarcodePlatform] to use.
  ///
  /// Defaults to [MethodChannelFlutterScanBarcode].
  static FlutterScanBarcodePlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [FlutterScanBarcodePlatform] when
  /// they register themselves.
  static set instance(FlutterScanBarcodePlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  /// Opens the scanner and completes with the first value found, or with
  /// [cancelValue] when the user closes the scanner.
  Future<String> scanBarcode(ScanOptions options) {
    throw UnimplementedError('scanBarcode() has not been implemented.');
  }

  /// Opens the scanner in continuous mode. Values are delivered through
  /// [continuousScanResults].
  Future<void> startContinuousScan(ScanOptions options) {
    throw UnimplementedError('startContinuousScan() has not been implemented.');
  }

  /// Broadcast stream of values found in continuous mode. Emits
  /// [cancelValue] when the scanner is closed, and an error when the scanner
  /// cannot run (for example when camera permission is denied).
  Stream<String> get continuousScanResults {
    throw UnimplementedError(
      'continuousScanResults has not been implemented.',
    );
  }
}
