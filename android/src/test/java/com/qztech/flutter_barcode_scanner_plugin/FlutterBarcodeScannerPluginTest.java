package com.qztech.flutter_barcode_scanner_plugin;

import static org.junit.Assert.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;

import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

import java.util.HashMap;
import java.util.Map;

import org.junit.Test;

/**
 * JVM unit tests for the method channel handling of {@link FlutterBarcodeScannerPlugin}.
 *
 * <p>Run with {@code ./gradlew :flutter_scan_barcode:testDebugUnitTest} from {@code example/android}.
 */
public class FlutterBarcodeScannerPluginTest {

    @Test
    public void unknownMethod_isNotImplemented() {
        FlutterBarcodeScannerPlugin plugin = new FlutterBarcodeScannerPlugin();
        MethodChannel.Result result = mock(MethodChannel.Result.class);

        plugin.onMethodCall(new MethodCall("getPlatformVersion", null), result);

        verify(result).notImplemented();
    }

    @Test
    public void scanBarcode_withoutMapArguments_returnsInvalidArguments() {
        FlutterBarcodeScannerPlugin plugin = new FlutterBarcodeScannerPlugin();
        MethodChannel.Result result = mock(MethodChannel.Result.class);

        plugin.onMethodCall(new MethodCall("scanBarcode", "oops"), result);

        verify(result).error(eq(FlutterBarcodeScannerPlugin.ERROR_INVALID_ARGUMENTS), anyString(), any());
    }

    @Test
    public void scanBarcode_withoutActivity_returnsNoActivity() {
        FlutterBarcodeScannerPlugin plugin = new FlutterBarcodeScannerPlugin();
        MethodChannel.Result result = mock(MethodChannel.Result.class);
        Map<String, Object> args = new HashMap<>();
        args.put("isContinuousScan", false);

        plugin.onMethodCall(new MethodCall("scanBarcode", args), result);

        verify(result).error(eq(FlutterBarcodeScannerPlugin.ERROR_NO_ACTIVITY), anyString(), any());
    }

    @Test
    public void normalizeScanMode_mapsDefaultAndUnknownToQr() {
        int qr = BarcodeCaptureActivity.SCAN_MODE_ENUM.QR.ordinal();
        int barcode = BarcodeCaptureActivity.SCAN_MODE_ENUM.BARCODE.ordinal();
        int def = BarcodeCaptureActivity.SCAN_MODE_ENUM.DEFAULT.ordinal();

        assertEquals(qr, FlutterBarcodeScannerPlugin.normalizeScanMode(qr));
        assertEquals(barcode, FlutterBarcodeScannerPlugin.normalizeScanMode(barcode));
        assertEquals(qr, FlutterBarcodeScannerPlugin.normalizeScanMode(def));
        assertEquals(qr, FlutterBarcodeScannerPlugin.normalizeScanMode(null));
        assertEquals(qr, FlutterBarcodeScannerPlugin.normalizeScanMode("1"));
    }
}
