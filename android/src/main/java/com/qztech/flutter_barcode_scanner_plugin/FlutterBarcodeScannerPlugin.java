package com.qztech.flutter_barcode_scanner_plugin;

import android.app.Activity;
import android.content.Intent;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.annotation.VisibleForTesting;

import java.util.Map;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.EventChannel.StreamHandler;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;
import io.flutter.plugin.common.PluginRegistry.ActivityResultListener;

/**
 * Flutter plugin entry point for flutter_scan_barcode on Android.
 *
 * <p>Single scans are delivered through the {@code scanBarcode} method call result. Continuous
 * scans are delivered through the {@code flutter_barcode_scanner_receiver} event channel; the
 * value {@link #CANCEL_VALUE} is emitted when the scanner screen is closed.
 */
public class FlutterBarcodeScannerPlugin
        implements FlutterPlugin, MethodCallHandler, ActivityResultListener, StreamHandler, ActivityAware {

    private static final String TAG = "FlutterBarcodeScanner";

    static final String METHOD_CHANNEL = "flutter_barcode_scanner";
    static final String EVENT_CHANNEL = "flutter_barcode_scanner_receiver";

    /** Value returned / emitted when the user closes the scanner without a result. */
    public static final String CANCEL_VALUE = "-1";

    static final String ERROR_NO_ACTIVITY = "NO_ACTIVITY";
    static final String ERROR_ALREADY_ACTIVE = "ALREADY_ACTIVE";
    static final String ERROR_PERMISSION_DENIED = "PERMISSION_DENIED";
    static final String ERROR_CAMERA_UNAVAILABLE = "CAMERA_UNAVAILABLE";
    static final String ERROR_INVALID_ARGUMENTS = "INVALID_ARGUMENTS";
    static final String ERROR_SCAN_FAILED = "SCAN_FAILED";

    static final String DEFAULT_LINE_COLOR = "#DC143C";
    static final String DEFAULT_CANCEL_TEXT = "Cancel";

    private static final int RC_BARCODE_CAPTURE = 9001;

    @Nullable
    private static Handler mainHandler;

    /** Event sink for continuous scans. Only touched on the main thread. */
    @Nullable
    private static EventChannel.EventSink barcodeStream;

    @Nullable
    private MethodChannel channel;
    @Nullable
    private EventChannel eventChannel;
    @Nullable
    private ActivityPluginBinding activityBinding;
    @Nullable
    private Result pendingResult;

    // ---------------------------------------------------------------------------------------------
    // FlutterPlugin
    // ---------------------------------------------------------------------------------------------

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        channel = new MethodChannel(binding.getBinaryMessenger(), METHOD_CHANNEL);
        channel.setMethodCallHandler(this);
        eventChannel = new EventChannel(binding.getBinaryMessenger(), EVENT_CHANNEL);
        eventChannel.setStreamHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        if (channel != null) {
            channel.setMethodCallHandler(null);
            channel = null;
        }
        if (eventChannel != null) {
            eventChannel.setStreamHandler(null);
            eventChannel = null;
        }
        barcodeStream = null;
    }

    // ---------------------------------------------------------------------------------------------
    // ActivityAware
    // ---------------------------------------------------------------------------------------------

    @Override
    public void onAttachedToActivity(@NonNull ActivityPluginBinding binding) {
        activityBinding = binding;
        binding.addActivityResultListener(this);
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {
        onDetachedFromActivity();
    }

    @Override
    public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding binding) {
        onAttachedToActivity(binding);
    }

    @Override
    public void onDetachedFromActivity() {
        if (activityBinding != null) {
            activityBinding.removeActivityResultListener(this);
            activityBinding = null;
        }
    }

    // ---------------------------------------------------------------------------------------------
    // MethodCallHandler
    // ---------------------------------------------------------------------------------------------

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull Result result) {
        if (!"scanBarcode".equals(call.method)) {
            result.notImplemented();
            return;
        }
        if (!(call.arguments instanceof Map)) {
            result.error(ERROR_INVALID_ARGUMENTS, "Expected a map of arguments, got: " + call.arguments, null);
            return;
        }
        Activity activity = activityBinding != null ? activityBinding.getActivity() : null;
        if (activity == null) {
            result.error(ERROR_NO_ACTIVITY, "flutter_scan_barcode requires a foreground activity.", null);
            return;
        }

        Map<?, ?> args = (Map<?, ?>) call.arguments;
        boolean isContinuousScan = getBoolean(args, "isContinuousScan", false);

        if (!isContinuousScan && pendingResult != null) {
            result.error(ERROR_ALREADY_ACTIVE, "A barcode scan is already in progress.", null);
            return;
        }

        Intent intent = new Intent(activity, BarcodeCaptureActivity.class)
                .putExtra(BarcodeCaptureActivity.EXTRA_CANCEL_TEXT,
                        nonEmpty(getString(args, "cancelButtonText"), DEFAULT_CANCEL_TEXT))
                .putExtra(BarcodeCaptureActivity.EXTRA_LINE_COLOR,
                        nonEmpty(getString(args, "lineColor"), DEFAULT_LINE_COLOR))
                .putExtra(BarcodeCaptureActivity.EXTRA_SHOW_FLASH, getBoolean(args, "isShowFlashIcon", false))
                .putExtra(BarcodeCaptureActivity.EXTRA_SCAN_MODE, normalizeScanMode(args.get("scanMode")))
                .putExtra(BarcodeCaptureActivity.EXTRA_CONTINUOUS, isContinuousScan);

        try {
            if (isContinuousScan) {
                activity.startActivity(intent);
                // Results are delivered through the event channel.
                result.success(null);
            } else {
                pendingResult = result;
                activity.startActivityForResult(intent, RC_BARCODE_CAPTURE);
            }
        } catch (Exception e) {
            Log.e(TAG, "Unable to start the scanner activity", e);
            pendingResult = null;
            result.error(ERROR_SCAN_FAILED, "Unable to start the scanner: " + e.getMessage(), null);
        }
    }

    // ---------------------------------------------------------------------------------------------
    // ActivityResultListener
    // ---------------------------------------------------------------------------------------------

    @Override
    public boolean onActivityResult(int requestCode, int resultCode, @Nullable Intent data) {
        if (requestCode != RC_BARCODE_CAPTURE) {
            return false;
        }
        Result result = pendingResult;
        pendingResult = null;
        if (result == null) {
            return true;
        }

        if (resultCode == Activity.RESULT_OK) {
            String value = data != null ? data.getStringExtra(BarcodeCaptureActivity.EXTRA_BARCODE) : null;
            result.success(value != null ? value : CANCEL_VALUE);
        } else if (resultCode == BarcodeCaptureActivity.RESULT_PERMISSION_DENIED) {
            result.error(ERROR_PERMISSION_DENIED, "Camera permission was denied.", null);
        } else if (resultCode == BarcodeCaptureActivity.RESULT_CAMERA_UNAVAILABLE) {
            result.error(ERROR_CAMERA_UNAVAILABLE, "The camera could not be started.", null);
        } else {
            result.success(CANCEL_VALUE);
        }
        return true;
    }

    // ---------------------------------------------------------------------------------------------
    // StreamHandler
    // ---------------------------------------------------------------------------------------------

    @Override
    public void onListen(Object arguments, EventChannel.EventSink events) {
        barcodeStream = events;
    }

    @Override
    public void onCancel(Object arguments) {
        barcodeStream = null;
    }

    /**
     * Delivers a value to the continuous-scan stream. Safe to call from any thread and when nobody
     * is listening.
     */
    static void onBarcodeScanReceiver(@Nullable final String value) {
        if (value == null || value.isEmpty()) {
            return;
        }
        postToMain(new Runnable() {
            @Override
            public void run() {
                EventChannel.EventSink sink = barcodeStream;
                if (sink != null) {
                    sink.success(value);
                }
            }
        });
    }

    /** Delivers an error to the continuous-scan stream. Safe to call from any thread. */
    static void onBarcodeScanError(final String code, final String message) {
        postToMain(new Runnable() {
            @Override
            public void run() {
                EventChannel.EventSink sink = barcodeStream;
                if (sink != null) {
                    sink.error(code, message, null);
                }
            }
        });
    }

    private static void postToMain(Runnable runnable) {
        if (mainHandler == null) {
            mainHandler = new Handler(Looper.getMainLooper());
        }
        mainHandler.post(runnable);
    }

    // ---------------------------------------------------------------------------------------------
    // Helpers
    // ---------------------------------------------------------------------------------------------

    @VisibleForTesting
    static int normalizeScanMode(@Nullable Object value) {
        if (value instanceof Number) {
            int mode = ((Number) value).intValue();
            if (mode == BarcodeCaptureActivity.SCAN_MODE_ENUM.BARCODE.ordinal()) {
                return mode;
            }
        }
        // QR and DEFAULT (and anything unknown) use the square QR overlay.
        return BarcodeCaptureActivity.SCAN_MODE_ENUM.QR.ordinal();
    }

    @Nullable
    private static String getString(Map<?, ?> args, String key) {
        Object value = args.get(key);
        return value instanceof String ? (String) value : null;
    }

    private static boolean getBoolean(Map<?, ?> args, String key, boolean fallback) {
        Object value = args.get(key);
        return value instanceof Boolean ? (Boolean) value : fallback;
    }

    private static String nonEmpty(@Nullable String value, String fallback) {
        return value == null || value.trim().isEmpty() ? fallback : value;
    }
}
