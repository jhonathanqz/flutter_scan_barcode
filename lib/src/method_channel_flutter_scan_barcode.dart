import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'flutter_scan_barcode_platform_interface.dart';
import 'scan_options.dart';

/// An implementation of [FlutterScanBarcodePlatform] that uses method and
/// event channels.
class MethodChannelFlutterScanBarcode extends FlutterScanBarcodePlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final MethodChannel methodChannel = const MethodChannel(
    'flutter_barcode_scanner',
  );

  /// The event channel that delivers continuous scan results.
  @visibleForTesting
  final EventChannel eventChannel = const EventChannel(
    'flutter_barcode_scanner_receiver',
  );

  Stream<String>? _continuousScanResults;

  @override
  Future<String> scanBarcode(ScanOptions options) async {
    final result = await methodChannel.invokeMethod<String>(
      'scanBarcode',
      options.toMap(isContinuousScan: false),
    );
    return result ?? FlutterScanBarcodePlatform.cancelValue;
  }

  @override
  Future<void> startContinuousScan(ScanOptions options) {
    return methodChannel.invokeMethod<void>(
      'scanBarcode',
      options.toMap(isContinuousScan: true),
    );
  }

  @override
  Stream<String> get continuousScanResults => _continuousScanResults ??=
      eventChannel.receiveBroadcastStream().map((event) => event.toString());
}
