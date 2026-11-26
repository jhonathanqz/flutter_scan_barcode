import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_scan_barcode/flutter_scan_barcode.dart';
import 'package:flutter_scan_barcode/flutter_scan_barcode_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class FakeFlutterScanBarcodePlatform
    with MockPlatformInterfaceMixin
    implements FlutterScanBarcodePlatform {
  final List<ScanOptions> scanCalls = [];
  final List<ScanOptions> continuousCalls = [];
  final StreamController<String> results = StreamController.broadcast();

  Future<String> Function(ScanOptions options) onScan = (_) async => 'value';
  Future<void> Function(ScanOptions options) onStart = (_) async {};

  @override
  Future<String> scanBarcode(ScanOptions options) {
    scanCalls.add(options);
    return onScan(options);
  }

  @override
  Future<void> startContinuousScan(ScanOptions options) {
    continuousCalls.add(options);
    return onStart(options);
  }

  @override
  Stream<String> get continuousScanResults => results.stream;
}

void main() {
  final initialPlatform = FlutterScanBarcodePlatform.instance;
  late FakeFlutterScanBarcodePlatform fake;

  setUp(() {
    fake = FakeFlutterScanBarcodePlatform();
    FlutterScanBarcodePlatform.instance = fake;
  });

  tearDown(() => fake.results.close());

  test('default instance is MethodChannelFlutterScanBarcode', () {
    expect(initialPlatform, isA<MethodChannelFlutterScanBarcode>());
  });

  group('scan', () {
    test('returns the scanned value and forwards options', () async {
      const options = ScanOptions(
        lineColor: '#00ff00',
        cancelButtonText: 'Close',
        showFlashIcon: false,
        scanMode: ScanMode.BARCODE,
      );

      expect(await FlutterBarcodeScan.scan(options: options), 'value');
      expect(fake.scanCalls.single, options);
    });

    test('returns null when the user cancels', () async {
      fake.onScan = (_) async => FlutterBarcodeScan.cancelValue;

      expect(await FlutterBarcodeScan.scan(), isNull);
    });

    test('propagates platform errors', () {
      fake.onScan = (_) async =>
          throw PlatformException(code: ScanErrorCode.permissionDenied);

      expect(
        FlutterBarcodeScan.scan(),
        throwsA(
          isA<PlatformException>().having(
            (e) => e.code,
            'code',
            ScanErrorCode.permissionDenied,
          ),
        ),
      );
    });
  });

  group('scanBarcode (legacy)', () {
    test('maps positional arguments to options', () async {
      fake.onScan = (_) async => '12345';

      final value = await FlutterBarcodeScan.scanBarcode(
        '#ff6666',
        'Cancelar',
        true,
        ScanMode.QR,
      );

      expect(value, '12345');
      expect(
        fake.scanCalls.single,
        const ScanOptions(
          lineColor: '#ff6666',
          cancelButtonText: 'Cancelar',
          showFlashIcon: true,
          scanMode: ScanMode.QR,
        ),
      );
    });

    test('returns -1 on cancel', () async {
      fake.onScan = (_) async => '-1';

      expect(
        await FlutterBarcodeScan.scanBarcode('', '', false, ScanMode.DEFAULT),
        '-1',
      );
    });

    for (final code in [
      ScanErrorCode.permissionDenied,
      ScanErrorCode.cameraUnavailable,
    ]) {
      test('returns -1 on $code', () async {
        fake.onScan = (_) async => throw PlatformException(code: code);

        expect(
          await FlutterBarcodeScan.scanBarcode('', '', false, ScanMode.QR),
          '-1',
        );
      });
    }

    test('rethrows other platform errors', () {
      fake.onScan = (_) async =>
          throw PlatformException(code: ScanErrorCode.alreadyActive);

      expect(
        FlutterBarcodeScan.scanBarcode('', '', false, ScanMode.QR),
        throwsA(isA<PlatformException>()),
      );
    });
  });

  group('scanStream', () {
    test('starts on listen, emits values and completes on cancel', () async {
      final stream = FlutterBarcodeScan.scanStream(
        options: const ScanOptions(scanMode: ScanMode.BARCODE),
      );
      expect(fake.continuousCalls, isEmpty);

      final values = <String>[];
      final done = Completer<void>();
      stream.listen(values.add, onDone: done.complete);
      await pumpEventQueue();
      expect(fake.continuousCalls.single.scanMode, ScanMode.BARCODE);

      fake.results
        ..add('a')
        ..add('b')
        ..add('-1')
        ..add('ignored');
      await done.future;

      expect(values, ['a', 'b']);
    });

    test('emits an error and completes when the platform fails', () async {
      final stream = FlutterBarcodeScan.scanStream();
      final errors = <Object>[];
      final done = Completer<void>();
      stream.listen(null, onError: errors.add, onDone: done.complete);
      await pumpEventQueue();

      fake.results.addError(
        PlatformException(code: ScanErrorCode.permissionDenied),
      );
      await done.future;

      expect(errors.single, isA<PlatformException>());
    });

    test('emits an error when the scanner cannot be started', () async {
      fake.onStart =
          (_) async => throw PlatformException(code: ScanErrorCode.noActivity);

      await expectLater(
        FlutterBarcodeScan.scanStream(),
        emitsInOrder([emitsError(isA<PlatformException>()), emitsDone]),
      );
    });
  });

  group('getBarcodeStreamReceiver (legacy)', () {
    test('starts scanning and maps errors to -1', () async {
      final stream = FlutterBarcodeScan.getBarcodeStreamReceiver(
        '#ff6666',
        'Cancel',
        true,
        ScanMode.QR,
      )!;
      expect(fake.continuousCalls, hasLength(1));

      final values = <dynamic>[];
      final sub = stream.listen(values.add);
      fake.results
        ..add('a')
        ..addError(PlatformException(code: ScanErrorCode.permissionDenied));
      await pumpEventQueue();
      await sub.cancel();

      expect(values, ['a', '-1']);
    });
  });

  group('ScanOptions', () {
    test('has sensible defaults', () {
      const options = ScanOptions();
      expect(options.lineColor, ScanOptions.defaultLineColor);
      expect(options.cancelButtonText, ScanOptions.defaultCancelButtonText);
      expect(options.showFlashIcon, isTrue);
      expect(options.scanMode, ScanMode.DEFAULT);
    });

    test('toMap uses the native argument names', () {
      const options = ScanOptions(
        lineColor: '#123456',
        cancelButtonText: 'Back',
        showFlashIcon: false,
        scanMode: ScanMode.BARCODE,
      );

      expect(options.toMap(isContinuousScan: true), {
        'lineColor': '#123456',
        'cancelButtonText': 'Back',
        'isShowFlashIcon': false,
        'isContinuousScan': true,
        'scanMode': ScanMode.BARCODE.index,
      });
    });

    test('toMap falls back to defaults for empty strings', () {
      final map = const ScanOptions(
        lineColor: '',
        cancelButtonText: '  ',
      ).toMap(isContinuousScan: false);

      expect(map['lineColor'], ScanOptions.defaultLineColor);
      expect(map['cancelButtonText'], ScanOptions.defaultCancelButtonText);
    });

    test('copyWith, equality and hashCode', () {
      const options = ScanOptions();
      final copy = options.copyWith(scanMode: ScanMode.QR);

      expect(copy.scanMode, ScanMode.QR);
      expect(copy, isNot(options));
      expect(copy.copyWith(scanMode: ScanMode.DEFAULT), options);
      expect(
        copy.copyWith(scanMode: ScanMode.DEFAULT).hashCode,
        options.hashCode,
      );
    });

    test('hexFromColor produces #AARRGGBB', () {
      expect(ScanOptions.hexFromColor(const Color(0xFFFF6666)), '#ffff6666');
      expect(ScanOptions.hexFromColor(const Color(0x0000000A)), '#0000000a');
    });
  });

  test('scan mode indexes match the native enums', () {
    expect(ScanMode.QR.index, 0);
    expect(ScanMode.BARCODE.index, 1);
    expect(ScanMode.DEFAULT.index, 2);
  });
}
