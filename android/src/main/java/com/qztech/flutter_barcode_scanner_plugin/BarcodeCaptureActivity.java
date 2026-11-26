/*
 * Copyright (C) The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
package com.qztech.flutter_barcode_scanner_plugin;

import android.Manifest;
import android.annotation.SuppressLint;
import android.app.Activity;
import android.app.AlertDialog;
import android.app.Dialog;
import android.content.Context;
import android.content.DialogInterface;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.hardware.Camera;
import android.os.Bundle;
import android.util.Log;
import android.view.GestureDetector;
import android.view.MotionEvent;
import android.view.ScaleGestureDetector;
import android.view.View;
import android.widget.Button;
import android.widget.ImageView;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.app.ActivityCompat;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;

import com.google.android.gms.common.ConnectionResult;
import com.google.android.gms.common.GoogleApiAvailability;
import com.google.android.gms.vision.MultiProcessor;
import com.google.android.gms.vision.barcode.Barcode;
import com.google.android.gms.vision.barcode.BarcodeDetector;
import com.google.android.material.snackbar.Snackbar;
import com.qztech.flutter_barcode_scanner_plugin.camera.CameraSource;
import com.qztech.flutter_barcode_scanner_plugin.camera.CameraSourcePreview;
import com.qztech.flutter_barcode_scanner_plugin.camera.GraphicOverlay;

import java.io.IOException;

/**
 * Full screen scanner. Detects barcodes with the rear facing camera and returns the first value
 * found (single scan) or forwards every new value to the plugin (continuous scan).
 */
public final class BarcodeCaptureActivity extends AppCompatActivity
        implements BarcodeGraphicTracker.BarcodeUpdateListener, View.OnClickListener {

    private static final String TAG = "BarcodeCaptureActivity";

    // Intent extras (input).
    static final String EXTRA_CANCEL_TEXT = "cancelButtonText";
    static final String EXTRA_LINE_COLOR = "lineColor";
    static final String EXTRA_SHOW_FLASH = "isShowFlashIcon";
    static final String EXTRA_SCAN_MODE = "scanMode";
    static final String EXTRA_CONTINUOUS = "isContinuousScan";

    // Intent extras (output).
    static final String EXTRA_BARCODE = "barcode";

    // Result codes.
    static final int RESULT_PERMISSION_DENIED = Activity.RESULT_FIRST_USER + 1;
    static final int RESULT_CAMERA_UNAVAILABLE = Activity.RESULT_FIRST_USER + 2;

    // intent request code to handle updating play services if needed.
    private static final int RC_HANDLE_GMS = 9001;

    // permission request codes need to be < 256
    private static final int RC_HANDLE_CAMERA_PERM = 2;

    private CameraSource mCameraSource;
    private CameraSourcePreview mPreview;
    private GraphicOverlay<BarcodeGraphic> mGraphicOverlay;

    // helper objects for detecting taps and pinches.
    private ScaleGestureDetector scaleGestureDetector;
    private GestureDetector gestureDetector;

    private ImageView imgViewBarcodeCaptureUseFlash;

    private boolean isContinuousScan;
    /** Guards against delivering more than one result / close event. */
    private boolean resultDelivered;

    public enum SCAN_MODE_ENUM {
        QR,
        BARCODE,
        DEFAULT
    }

    enum USE_FLASH {
        ON,
        OFF
    }

    private int flashStatus = USE_FLASH.OFF.ordinal();

    /**
     * Initializes the UI and creates the detector pipeline.
     */
    @Override
    public void onCreate(Bundle icicle) {
        super.onCreate(icicle);
        setContentView(R.layout.barcode_capture);

        Intent intent = getIntent();
        isContinuousScan = intent.getBooleanExtra(EXTRA_CONTINUOUS, false);

        String buttonText = intent.getStringExtra(EXTRA_CANCEL_TEXT);
        if (buttonText == null || buttonText.trim().isEmpty()) {
            buttonText = FlutterBarcodeScannerPlugin.DEFAULT_CANCEL_TEXT;
        }

        applySystemBarInsets(findViewById(R.id.topLayout));

        Button btnBarcodeCaptureCancel = findViewById(R.id.btnBarcodeCaptureCancel);
        btnBarcodeCaptureCancel.setText(buttonText);
        btnBarcodeCaptureCancel.setOnClickListener(this);

        imgViewBarcodeCaptureUseFlash = findViewById(R.id.imgViewBarcodeCaptureUseFlash);
        imgViewBarcodeCaptureUseFlash.setOnClickListener(this);
        boolean showFlash = intent.getBooleanExtra(EXTRA_SHOW_FLASH, false)
                && getPackageManager().hasSystemFeature(PackageManager.FEATURE_CAMERA_FLASH);
        imgViewBarcodeCaptureUseFlash.setVisibility(showFlash ? View.VISIBLE : View.GONE);

        ImageView imgViewSwitchCamera = findViewById(R.id.imgViewSwitchCamera);
        imgViewSwitchCamera.setOnClickListener(this);

        mPreview = findViewById(R.id.preview);
        mGraphicOverlay = findViewById(R.id.graphicOverlay);
        mGraphicOverlay.configure(
                parseColor(intent.getStringExtra(EXTRA_LINE_COLOR)),
                intent.getIntExtra(EXTRA_SCAN_MODE, SCAN_MODE_ENUM.QR.ordinal()) != SCAN_MODE_ENUM.BARCODE.ordinal());

        gestureDetector = new GestureDetector(this, new CaptureGestureListener());
        scaleGestureDetector = new ScaleGestureDetector(this, new ScaleListener());

        // Check for the camera permission before accessing the camera.  If the
        // permission is not granted yet, request permission.
        int rc = ActivityCompat.checkSelfPermission(this, Manifest.permission.CAMERA);
        if (rc == PackageManager.PERMISSION_GRANTED) {
            createCameraSource(true, false, CameraSource.CAMERA_FACING_BACK);
        } else {
            requestCameraPermission();
        }
    }

    /** Keeps the controls clear of the status/navigation bars (edge-to-edge on API 35+). */
    private static void applySystemBarInsets(View root) {
        ViewCompat.setOnApplyWindowInsetsListener(root, (view, windowInsets) -> {
            Insets insets = windowInsets.getInsets(
                    WindowInsetsCompat.Type.systemBars() | WindowInsetsCompat.Type.displayCutout());
            view.setPadding(insets.left, insets.top, insets.right, insets.bottom);
            return WindowInsetsCompat.CONSUMED;
        });
    }

    static int parseColor(String value) {
        if (value != null) {
            try {
                return Color.parseColor(value.trim());
            } catch (IllegalArgumentException e) {
                Log.w(TAG, "Invalid lineColor '" + value + "', using default.");
            }
        }
        return Color.parseColor(FlutterBarcodeScannerPlugin.DEFAULT_LINE_COLOR);
    }

    /**
     * Handles the requesting of the camera permission.  This includes
     * showing a "Snackbar" message of why the permission is needed then
     * sending the request.
     */
    private void requestCameraPermission() {
        final String[] permissions = new String[]{Manifest.permission.CAMERA};

        if (!ActivityCompat.shouldShowRequestPermissionRationale(this,
                Manifest.permission.CAMERA)) {
            ActivityCompat.requestPermissions(this, permissions, RC_HANDLE_CAMERA_PERM);
            return;
        }

        final Activity thisActivity = this;

        View.OnClickListener listener = view -> ActivityCompat.requestPermissions(thisActivity, permissions,
                RC_HANDLE_CAMERA_PERM);

        findViewById(R.id.topLayout).setOnClickListener(listener);
        Snackbar.make(mGraphicOverlay, R.string.permission_camera_rationale,
                        Snackbar.LENGTH_INDEFINITE)
                .setAction(R.string.ok, listener)
                .show();
    }

    @Override
    public boolean onTouchEvent(MotionEvent e) {
        boolean b = scaleGestureDetector != null && scaleGestureDetector.onTouchEvent(e);
        boolean c = gestureDetector != null && gestureDetector.onTouchEvent(e);
        return b || c || super.onTouchEvent(e);
    }

    /**
     * Creates the camera. Note that this uses a higher resolution in comparison
     * to other detection examples to enable the barcode detector to detect small barcodes
     * at long distances.
     */
    @SuppressLint("InlinedApi")
    private void createCameraSource(boolean autoFocus, boolean useFlash, int cameraFacing) {
        Context context = getApplicationContext();

        // A barcode detector is created to track barcodes.  An associated multi-processor instance
        // is set to receive the barcode detection results, track the barcodes, and maintain
        // graphics for each barcode on screen.  The factory is used by the multi-processor to
        // create a separate tracker instance for each barcode.
        BarcodeDetector barcodeDetector = new BarcodeDetector.Builder(context).build();
        BarcodeTrackerFactory barcodeFactory = new BarcodeTrackerFactory(mGraphicOverlay, this);
        barcodeDetector.setProcessor(
                new MultiProcessor.Builder<>(barcodeFactory).build());

        if (!barcodeDetector.isOperational()) {
            // Check for low storage.  If there is low storage, the native library will not be
            // downloaded, so detection will not become operational.
            IntentFilter lowstorageFilter = new IntentFilter(Intent.ACTION_DEVICE_STORAGE_LOW);
            boolean hasLowStorage = registerReceiver(null, lowstorageFilter) != null;

            if (hasLowStorage) {
                Toast.makeText(this, R.string.low_storage_error, Toast.LENGTH_LONG).show();
            }
        }

        CameraSource.Builder builder = new CameraSource.Builder(context, barcodeDetector)
                .setFacing(cameraFacing)
                .setRequestedPreviewSize(1600, 1024)
                .setRequestedFps(30.0f)
                .setFlashMode(useFlash ? Camera.Parameters.FLASH_MODE_TORCH : null)
                .setFocusMode(autoFocus ? Camera.Parameters.FOCUS_MODE_CONTINUOUS_PICTURE : null);

        // Stop & release current camera source before creating a new one.
        if (mCameraSource != null) {
            mCameraSource.stop();
            mCameraSource.release();
        }
        mCameraSource = builder.build();
    }

    /**
     * Restarts the camera.
     */
    @Override
    protected void onResume() {
        super.onResume();
        startCameraSource();
    }

    /**
     * Stops the camera.
     */
    @Override
    protected void onPause() {
        super.onPause();
        if (mPreview != null) {
            mPreview.stop();
        }
    }

    /**
     * Releases the resources associated with the camera source, the associated detectors, and the
     * rest of the processing pipeline.
     */
    @Override
    protected void onDestroy() {
        super.onDestroy();
        if (mPreview != null) {
            mPreview.release();
        }
        // Back button, cancel button or system finishing the screen: tell continuous listeners
        // that the scanner is closed. Not triggered by configuration changes.
        if (isFinishing()) {
            notifyContinuousClosed();
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode,
                                           @NonNull String[] permissions,
                                           @NonNull int[] grantResults) {
        if (requestCode != RC_HANDLE_CAMERA_PERM) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults);
            return;
        }

        if (grantResults.length != 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
            // we have permission, so create the camerasource. onResume() will start it.
            createCameraSource(true, false, CameraSource.CAMERA_FACING_BACK);
            return;
        }

        DialogInterface.OnClickListener listener = (dialog, id) -> finishWithPermissionDenied();

        new AlertDialog.Builder(this)
                .setTitle(R.string.permission_required_title)
                .setMessage(R.string.no_camera_permission)
                .setPositiveButton(R.string.ok, listener)
                .setOnCancelListener(dialog -> finishWithPermissionDenied())
                .show();
    }

    private void finishWithPermissionDenied() {
        finishWithError(RESULT_PERMISSION_DENIED, FlutterBarcodeScannerPlugin.ERROR_PERMISSION_DENIED,
                "Camera permission was denied.");
    }

    private void finishWithError(int resultCode, String errorCode, String message) {
        if (isContinuousScan) {
            if (!resultDelivered) {
                resultDelivered = true;
                FlutterBarcodeScannerPlugin.onBarcodeScanError(errorCode, message);
            }
        } else {
            setResult(resultCode);
        }
        finish();
    }

    /**
     * Starts or restarts the camera source, if it exists.  If the camera source doesn't exist yet
     * (e.g., because onResume was called before the camera source was created), this will be called
     * again when the camera source is created.
     */
    private void startCameraSource() throws SecurityException {
        // check that the device has play services available.
        int code = GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(
                getApplicationContext());
        if (code != ConnectionResult.SUCCESS) {
            Dialog dlg = GoogleApiAvailability.getInstance().getErrorDialog(this, code, RC_HANDLE_GMS);
            if (dlg != null) {
                dlg.show();
            }
        }

        if (mCameraSource != null) {
            try {
                mPreview.start(mCameraSource, mGraphicOverlay);
            } catch (IOException | RuntimeException e) {
                Log.e(TAG, "Unable to start camera source.", e);
                mCameraSource.release();
                mCameraSource = null;
                finishWithError(RESULT_CAMERA_UNAVAILABLE, FlutterBarcodeScannerPlugin.ERROR_CAMERA_UNAVAILABLE,
                        "The camera could not be started.");
            }
        }
    }

    /**
     * onTap returns the tapped barcode result to the calling Activity.
     *
     * @param rawX - the raw position of the tap
     * @param rawY - the raw position of the tap.
     * @return true if the activity is ending.
     */
    private boolean onTap(float rawX, float rawY) {
        // Find tap point in preview frame coordinates.
        int[] location = new int[2];
        mGraphicOverlay.getLocationOnScreen(location);
        float x = (rawX - location[0]) / mGraphicOverlay.getWidthScaleFactor();
        float y = (rawY - location[1]) / mGraphicOverlay.getHeightScaleFactor();

        // Find the barcode whose center is closest to the tapped point.
        Barcode best = null;
        float bestDistance = Float.MAX_VALUE;
        for (BarcodeGraphic graphic : mGraphicOverlay.getGraphics()) {
            Barcode barcode = graphic.getBarcode();
            if (barcode == null) {
                continue;
            }
            if (barcode.getBoundingBox().contains((int) x, (int) y)) {
                // Exact hit, no need to keep looking.
                best = barcode;
                break;
            }
            float dx = x - barcode.getBoundingBox().centerX();
            float dy = y - barcode.getBoundingBox().centerY();
            float distance = (dx * dx) + (dy * dy);  // actually squared distance
            if (distance < bestDistance) {
                best = barcode;
                bestDistance = distance;
            }
        }

        if (best != null) {
            onBarcodeDetected(best);
            return true;
        }
        return false;
    }

    @Override
    public void onClick(View v) {
        int i = v.getId();
        if (i == R.id.imgViewBarcodeCaptureUseFlash) {
            toggleFlash();
        } else if (i == R.id.btnBarcodeCaptureCancel) {
            // RESULT_CANCELED is the default result; continuous listeners are notified in onDestroy.
            finish();
        } else if (i == R.id.imgViewSwitchCamera && mCameraSource != null) {
            int currentFacing = mCameraSource.getCameraFacing();
            boolean autoFocus = mCameraSource.getFocusMode() != null;
            boolean useFlash = flashStatus == USE_FLASH.ON.ordinal();
            mPreview.stop();
            createCameraSource(autoFocus, useFlash, getInverseCameraFacing(currentFacing));
            startCameraSource();
        }
    }

    private void toggleFlash() {
        if (mCameraSource == null
                || !getPackageManager().hasSystemFeature(PackageManager.FEATURE_CAMERA_FLASH)) {
            Toast.makeText(this, R.string.flash_unavailable, Toast.LENGTH_SHORT).show();
            return;
        }
        boolean turnOn = flashStatus == USE_FLASH.OFF.ordinal();
        try {
            boolean applied = mCameraSource.setFlashMode(
                    turnOn ? Camera.Parameters.FLASH_MODE_TORCH : Camera.Parameters.FLASH_MODE_OFF);
            if (!applied) {
                Toast.makeText(this, R.string.flash_unavailable, Toast.LENGTH_SHORT).show();
                return;
            }
            flashStatus = turnOn ? USE_FLASH.ON.ordinal() : USE_FLASH.OFF.ordinal();
            imgViewBarcodeCaptureUseFlash.setImageResource(
                    turnOn ? R.drawable.ic_barcode_flash_on : R.drawable.ic_barcode_flash_off);
        } catch (RuntimeException e) {
            Log.e(TAG, "Unable to toggle flash", e);
            Toast.makeText(this, R.string.flash_unavailable, Toast.LENGTH_SHORT).show();
        }
    }

    private int getInverseCameraFacing(int cameraFacing) {
        if (cameraFacing == CameraSource.CAMERA_FACING_FRONT) {
            return CameraSource.CAMERA_FACING_BACK;
        }

        if (cameraFacing == CameraSource.CAMERA_FACING_BACK) {
            return CameraSource.CAMERA_FACING_FRONT;
        }

        // Fallback to camera at the back.
        return CameraSource.CAMERA_FACING_BACK;
    }

    private class CaptureGestureListener extends GestureDetector.SimpleOnGestureListener {
        @Override
        public boolean onSingleTapConfirmed(@NonNull MotionEvent e) {
            return onTap(e.getRawX(), e.getRawY()) || super.onSingleTapConfirmed(e);
        }
    }

    private class ScaleListener implements ScaleGestureDetector.OnScaleGestureListener {

        @Override
        public boolean onScale(@NonNull ScaleGestureDetector detector) {
            return false;
        }

        @Override
        public boolean onScaleBegin(@NonNull ScaleGestureDetector detector) {
            return true;
        }

        @Override
        public void onScaleEnd(@NonNull ScaleGestureDetector detector) {
            if (mCameraSource != null) {
                mCameraSource.doZoom(detector.getScaleFactor());
            }
        }
    }

    /**
     * Called by the tracker (detector thread) or by a tap (UI thread) when a barcode is found.
     */
    @Override
    public void onBarcodeDetected(final Barcode barcode) {
        if (barcode == null || barcode.rawValue == null || barcode.rawValue.isEmpty()) {
            return;
        }
        if (isContinuousScan) {
            FlutterBarcodeScannerPlugin.onBarcodeScanReceiver(barcode.rawValue);
            return;
        }
        runOnUiThread(() -> {
            if (resultDelivered || isFinishing()) {
                return;
            }
            resultDelivered = true;
            Intent data = new Intent();
            data.putExtra(EXTRA_BARCODE, barcode.rawValue);
            setResult(Activity.RESULT_OK, data);
            finish();
        });
    }

    private void notifyContinuousClosed() {
        if (isContinuousScan && !resultDelivered) {
            resultDelivered = true;
            FlutterBarcodeScannerPlugin.onBarcodeScanReceiver(FlutterBarcodeScannerPlugin.CANCEL_VALUE);
        }
    }
}
