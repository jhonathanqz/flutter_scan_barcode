import 'package:flutter_scan_barcode/flutter_scan_barcode.dart';
import 'package:flutter_scan_barcode/flutter_scan_barcode_platform_interface.dart';
import 'package:flutter_scan_barcode_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class FakePlatform
    with MockPlatformInterfaceMixin
    implements FlutterScanBarcodePlatform {
  String nextValue = '4006381333931';

  @override
  Future<String> scanBarcode(ScanOptions options) async => nextValue;

  @override
  Future<void> startContinuousScan(ScanOptions options) async {}

  @override
  Stream<String> get continuousScanResults => const Stream.empty();
}

void main() {
  late FakePlatform fake;

  setUp(() {
    fake = FakePlatform();
    FlutterScanBarcodePlatform.instance = fake;
  });

  testWidgets('shows the scanned value', (tester) async {
    await tester.pumpWidget(const MyApp());

    await tester.tap(find.text('Scan barcode'));
    await tester.pumpAndSettle();

    expect(find.text('Scanned: 4006381333931'), findsOneWidget);
  });

  testWidgets('shows a cancelled scan', (tester) async {
    fake.nextValue = FlutterBarcodeScan.cancelValue;
    await tester.pumpWidget(const MyApp());

    await tester.tap(find.text('Scan QR code'));
    await tester.pumpAndSettle();

    expect(find.text('Scan cancelled'), findsOneWidget);
  });
}
