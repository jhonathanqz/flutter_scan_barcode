import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_scan_barcode/flutter_scan_barcode.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'flutter_scan_barcode example',
      theme: ThemeData(colorSchemeSeed: Colors.indigo),
      home: const ScanPage(),
    );
  }
}

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  String _status = 'Nothing scanned yet';
  final List<String> _continuous = [];
  StreamSubscription<String>? _subscription;

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _scan(ScanMode mode) async {
    try {
      final value = await FlutterBarcodeScan.scan(
        options: ScanOptions(
          scanMode: mode,
          cancelButtonText: 'Cancel',
          lineColor: ScanOptions.hexFromColor(Colors.redAccent),
        ),
      );
      _setStatus(value == null ? 'Scan cancelled' : 'Scanned: $value');
    } on PlatformException catch (e) {
      _setStatus(_describeError(e));
    }
  }

  void _scanContinuously() {
    _subscription?.cancel();
    setState(_continuous.clear);
    _subscription = FlutterBarcodeScan.scanStream(
      options: const ScanOptions(scanMode: ScanMode.BARCODE),
    ).listen(
      (value) => setState(() => _continuous.add(value)),
      onError: (Object error) => _setStatus(
        error is PlatformException ? _describeError(error) : '$error',
      ),
      onDone: () => _setStatus(
        'Continuous scan closed (${_continuous.length} codes)',
      ),
    );
  }

  Future<void> _scanLegacy() async {
    final value = await FlutterBarcodeScan.scanBarcode(
      '#ff6666',
      'Cancel',
      true,
      ScanMode.QR,
    );
    _setStatus(
      value == FlutterBarcodeScan.cancelValue
          ? 'Legacy scan cancelled'
          : 'Legacy scan: $value',
    );
  }

  String _describeError(PlatformException e) {
    switch (e.code) {
      case ScanErrorCode.permissionDenied:
        return 'Camera permission denied. Enable it in the system settings.';
      case ScanErrorCode.cameraUnavailable:
        return 'No camera available on this device.';
      default:
        return 'Scan failed: ${e.code} ${e.message ?? ''}';
    }
  }

  void _setStatus(String status) {
    if (!mounted) return;
    setState(() => _status = status);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('flutter_scan_barcode')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.qr_code_scanner),
            title: const Text('Scan QR code'),
            onTap: () => _scan(ScanMode.QR),
          ),
          ListTile(
            leading: const Icon(Icons.barcode_reader),
            title: const Text('Scan barcode'),
            onTap: () => _scan(ScanMode.BARCODE),
          ),
          ListTile(
            leading: const Icon(Icons.all_inclusive),
            title: const Text('Continuous scan'),
            onTap: _scanContinuously,
          ),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('Legacy API (scanBarcode)'),
            onTap: _scanLegacy,
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(_status, key: const Key('status')),
          ),
          for (final value in _continuous)
            ListTile(dense: true, title: Text(value)),
        ],
      ),
    );
  }
}
