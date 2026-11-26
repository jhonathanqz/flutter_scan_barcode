import 'package:flutter/services.dart';
import 'package:flutter_scan_barcode/flutter_scan_barcode.dart';
import 'package:flutter_scan_barcode/flutter_scan_barcode_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final platform = MethodChannelFlutterScanBarcode();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  void mockMethod(Object? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(platform.methodChannel, (call) async {
      calls.add(call);
      return handler(call);
    });
  }

  setUp(calls.clear);

  tearDown(() {
    messenger.setMockMethodCallHandler(platform.methodChannel, null);
    messenger.setMockStreamHandler(platform.eventChannel, null);
  });

  test('uses the original channel names', () {
    expect(platform.methodChannel.name, 'flutter_barcode_scanner');
    expect(platform.eventChannel.name, 'flutter_barcode_scanner_receiver');
  });

  test('scanBarcode sends options and returns the result', () async {
    mockMethod((_) => '0123456789012');

    final result = await platform.scanBarcode(
      const ScanOptions(
        lineColor: '#000000',
        cancelButtonText: 'Close',
        showFlashIcon: true,
        scanMode: ScanMode.BARCODE,
      ),
    );

    expect(result, '0123456789012');
    expect(calls.single.method, 'scanBarcode');
    expect(calls.single.arguments, {
      'lineColor': '#000000',
      'cancelButtonText': 'Close',
      'isShowFlashIcon': true,
      'isContinuousScan': false,
      'scanMode': 1,
    });
  });

  test('scanBarcode maps a null result to the cancel value', () async {
    mockMethod((_) => null);

    expect(
      await platform.scanBarcode(const ScanOptions()),
      FlutterScanBarcodePlatform.cancelValue,
    );
  });

  test('scanBarcode surfaces native errors', () {
    messenger.setMockMethodCallHandler(platform.methodChannel, (call) async {
      throw PlatformException(code: ScanErrorCode.permissionDenied);
    });

    expect(
      platform.scanBarcode(const ScanOptions()),
      throwsA(
        isA<PlatformException>().having(
          (e) => e.code,
          'code',
          ScanErrorCode.permissionDenied,
        ),
      ),
    );
  });

  test('startContinuousScan sets isContinuousScan', () async {
    mockMethod((_) => null);

    await platform.startContinuousScan(const ScanOptions());

    expect(
      (calls.single.arguments as Map)['isContinuousScan'],
      isTrue,
    );
  });

  test('continuousScanResults forwards native events', () async {
    messenger.setMockStreamHandler(
      platform.eventChannel,
      MockStreamHandler.inline(
        onListen: (arguments, events) {
          events
            ..success('abc')
            ..success('-1')
            ..endOfStream();
        },
      ),
    );

    expect(await platform.continuousScanResults.toList(), ['abc', '-1']);
  });

  test('end to end: FlutterBarcodeScan.scanStream over channels', () async {
    final previous = FlutterScanBarcodePlatform.instance;
    addTearDown(() => FlutterScanBarcodePlatform.instance = previous);
    // Fresh instance: the results stream is cached per instance.
    final platform = MethodChannelFlutterScanBarcode();
    FlutterScanBarcodePlatform.instance = platform;

    late MockStreamHandlerEventSink sink;
    messenger.setMockStreamHandler(
      platform.eventChannel,
      MockStreamHandler.inline(onListen: (arguments, events) => sink = events),
    );
    mockMethod((_) {
      // The scanner "opens" and reports two codes, then the user cancels.
      sink
        ..success('first')
        ..success('second')
        ..success('-1');
      return null;
    });

    expect(await FlutterBarcodeScan.scanStream().toList(), [
      'first',
      'second',
    ]);
  });
}
