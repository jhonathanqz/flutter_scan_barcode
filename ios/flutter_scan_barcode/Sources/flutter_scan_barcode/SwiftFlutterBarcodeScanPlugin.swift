import AVFoundation
import Flutter
import UIKit

enum ScanMode: Int {
    case QR
    case BARCODE
    case DEFAULT

    var index: Int {
        return rawValue
    }
}

/// Bundle that holds the plugin images (CocoaPods framework/main bundle or SwiftPM resource bundle).
private let pluginBundle: Bundle = {
    #if SWIFT_PACKAGE
    return Bundle.module
    #else
    return Bundle(for: SwiftFlutterBarcodeScanPlugin.self)
    #endif
}()

private func pluginImage(_ name: String) -> UIImage? {
    return UIImage(named: name, in: pluginBundle, compatibleWith: nil)
}

public class SwiftFlutterBarcodeScanPlugin: NSObject, FlutterPlugin, ScanBarcodeDelegate, FlutterStreamHandler {

    /// Value returned / emitted when the user closes the scanner without a result.
    static let cancelValue = "-1"

    public static var lineColor: String = "#ff6666"
    public static var cancelButtonText: String = "Cancel"
    public static var isShowFlashIcon: Bool = false
    public static var isContinuousScan: Bool = false
    public static var scanMode = ScanMode.QR.index

    static var barcodeStream: FlutterEventSink?

    private var pendingResult: FlutterResult?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = SwiftFlutterBarcodeScanPlugin()
        let channel = FlutterMethodChannel(name: "flutter_barcode_scanner", binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(instance, channel: channel)
        let eventChannel = FlutterEventChannel(name: "flutter_barcode_scanner_receiver", binaryMessenger: registrar.messenger())
        eventChannel.setStreamHandler(instance)
    }

    // MARK: - FlutterStreamHandler

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        SwiftFlutterBarcodeScanPlugin.barcodeStream = events
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        SwiftFlutterBarcodeScanPlugin.barcodeStream = nil
        return nil
    }

    /// Sends a value to the continuous-scan stream, if someone is listening.
    public static func onBarcodeScanReceiver(barcode: String) {
        barcodeStream?(barcode)
    }

    static func onBarcodeScanError(code: String, message: String) {
        barcodeStream?(FlutterError(code: code, message: message, details: nil))
    }

    // MARK: - Method channel

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard call.method == "scanBarcode" else {
            result(FlutterMethodNotImplemented)
            return
        }
        let args = call.arguments as? [String: Any] ?? [:]

        if let colorCode = args["lineColor"] as? String, !colorCode.isEmpty {
            SwiftFlutterBarcodeScanPlugin.lineColor = colorCode
        } else {
            SwiftFlutterBarcodeScanPlugin.lineColor = "#ff6666"
        }
        if let buttonText = args["cancelButtonText"] as? String,
           !buttonText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            SwiftFlutterBarcodeScanPlugin.cancelButtonText = buttonText
        } else {
            SwiftFlutterBarcodeScanPlugin.cancelButtonText = "Cancel"
        }
        SwiftFlutterBarcodeScanPlugin.isShowFlashIcon = args["isShowFlashIcon"] as? Bool ?? false
        let isContinuousScan = args["isContinuousScan"] as? Bool ?? false

        if let scanModeReceived = args["scanMode"] as? Int, scanModeReceived == ScanMode.BARCODE.index {
            SwiftFlutterBarcodeScanPlugin.scanMode = ScanMode.BARCODE.index
        } else {
            // QR, DEFAULT and unknown values use the square QR window.
            SwiftFlutterBarcodeScanPlugin.scanMode = ScanMode.QR.index
        }

        if pendingResult != nil {
            result(FlutterError(code: "ALREADY_ACTIVE", message: "A barcode scan is already in progress.", details: nil))
            return
        }
        guard UIImagePickerController.isSourceTypeAvailable(.camera),
              AVCaptureDevice.default(for: .video) != nil else {
            let error = FlutterError(code: "CAMERA_UNAVAILABLE", message: "No camera is available on this device.", details: nil)
            if isContinuousScan {
                result(nil)
                SwiftFlutterBarcodeScanPlugin.onBarcodeScanError(code: error.code, message: error.message ?? "")
            } else {
                result(error)
            }
            return
        }

        SwiftFlutterBarcodeScanPlugin.isContinuousScan = isContinuousScan
        if isContinuousScan {
            // Results are delivered through the event channel.
            result(nil)
        } else {
            pendingResult = result
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            presentScanner()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted {
                        self.presentScanner()
                    } else {
                        self.permissionDenied()
                    }
                }
            }
        default:
            permissionDenied()
        }
    }

    private func presentScanner() {
        guard let presenter = SwiftFlutterBarcodeScanPlugin.topViewController() else {
            finish(with: FlutterError(code: "NO_ACTIVITY", message: "No view controller available to present the scanner.", details: nil))
            return
        }
        let controller = BarcodeScannerViewController()
        controller.delegate = self
        controller.modalPresentationStyle = .fullScreen
        presenter.present(controller, animated: true)
    }

    private func permissionDenied() {
        let message = "Camera permission was denied."
        if SwiftFlutterBarcodeScanPlugin.isContinuousScan && pendingResult == nil {
            SwiftFlutterBarcodeScanPlugin.onBarcodeScanError(code: "PERMISSION_DENIED", message: message)
        } else {
            finish(with: FlutterError(code: "PERMISSION_DENIED", message: message, details: nil))
        }
    }

    private func finish(with value: Any?) {
        guard let result = pendingResult else { return }
        pendingResult = nil
        result(value)
    }

    /// Finds the view controller currently on top, supporting both UIScene and legacy app delegates.
    static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.filter { $0.activationState == .foregroundActive }.flatMap { $0.windows }
            + scenes.flatMap { $0.windows }
        var root = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
        if root == nil {
            root = UIApplication.shared.delegate?.window??.rootViewController
        }
        while let presented = root?.presentedViewController, !presented.isBeingDismissed {
            root = presented
        }
        return root
    }

    // MARK: - ScanBarcodeDelegate

    public func userDidScanWith(barcode: String) {
        finish(with: barcode)
    }
}

protocol ScanBarcodeDelegate: AnyObject {
    func userDidScanWith(barcode: String)
}

/// Normalizes values so both platforms report the same content.
///
/// iOS reports UPC-A codes as EAN-13 with a leading zero, Android reports the 12 digit UPC-A value.
func normalizeBarcode(_ value: String, type: AVMetadataObject.ObjectType) -> String {
    if type == .ean13 && value.count == 13 && value.hasPrefix("0") && value.allSatisfy({ $0.isNumber }) {
        return String(value.dropFirst())
    }
    return value
}

class BarcodeScannerViewController: UIViewController {
    private let supportedCodeTypes = [AVMetadataObject.ObjectType.upce,
                                      AVMetadataObject.ObjectType.code39,
                                      AVMetadataObject.ObjectType.code39Mod43,
                                      AVMetadataObject.ObjectType.code93,
                                      AVMetadataObject.ObjectType.code128,
                                      AVMetadataObject.ObjectType.ean8,
                                      AVMetadataObject.ObjectType.ean13,
                                      AVMetadataObject.ObjectType.aztec,
                                      AVMetadataObject.ObjectType.pdf417,
                                      AVMetadataObject.ObjectType.itf14,
                                      AVMetadataObject.ObjectType.dataMatrix,
                                      AVMetadataObject.ObjectType.interleaved2of5,
                                      AVMetadataObject.ObjectType.qr]
    weak var delegate: ScanBarcodeDelegate?
    private var captureSession = AVCaptureSession()
    private var videoPreviewLayer: AVCaptureVideoPreviewLayer?
    private var qrCodeFrameView: UIView?
    private var scanlineRect = CGRect.zero
    private var scanlineStartY: CGFloat = 0
    private var scanlineStopY: CGFloat = 0
    private var scanLine: UIView = UIView()
    var screenSize = UIScreen.main.bounds
    private var isOrientationPortrait = true
    var screenHeight: CGFloat = 0
    let captureMetadataOutput = AVCaptureMetadataOutput()

    /// Set once a result (or close event) has been delivered.
    private var hasDeliveredResult = false
    /// Continuous scan de-duplication: the camera reports the same code on every frame.
    private var lastScannedValue: String?
    private var lastScannedAt = Date.distantPast
    private let duplicateInterval: TimeInterval = 1.5

    private lazy var xCor: CGFloat! = {
        return self.isOrientationPortrait ? (screenSize.width - (screenSize.width*0.8))/2 :
            (screenSize.width - (screenSize.width*0.6))/2
    }()
    private lazy var yCor: CGFloat! = {
        return self.isOrientationPortrait ? (screenSize.height - (screenSize.width*0.8))/2 :
            (screenSize.height - (screenSize.height*0.8))/2
    }()
    //Bottom view
    private lazy var bottomView: UIView! = {
        let view = UIView()
        view.backgroundColor = UIColor.black
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()

    /// Create and return flash button
    private lazy var flashIcon: UIButton! = {
        let flashButton = UIButton()
        flashButton.setTitle("Flash", for: .normal)
        flashButton.translatesAutoresizingMaskIntoConstraints = false
        flashButton.accessibilityLabel = "Flash"
        flashButton.setImage(pluginImage("ic_flash_off"), for: .normal)
        flashButton.addTarget(self, action: #selector(BarcodeScannerViewController.flashButtonClicked), for: .touchUpInside)
        return flashButton
    }()

    /// Create and return switch camera button
    private lazy var switchCameraButton: UIButton! = {
        let button = UIButton()
        button.translatesAutoresizingMaskIntoConstraints = false
        button.accessibilityLabel = "Switch camera"
        button.setImage(pluginImage("ic_switch_camera"), for: .normal)
        button.addTarget(self, action: #selector(BarcodeScannerViewController.switchCameraButtonClicked), for: .touchUpInside)
        return button
    }()

    /// Create and return cancel button
    public lazy var cancelButton: UIButton! = {
        let view = UIButton()
        view.setTitle(SwiftFlutterBarcodeScanPlugin.cancelButtonText, for: .normal)
        view.translatesAutoresizingMaskIntoConstraints = false
        view.addTarget(self, action: #selector(BarcodeScannerViewController.cancelButtonClicked), for: .touchUpInside)
        return view
    }()

    override public func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        self.isOrientationPortrait = isPortraitOrientation
        self.initUIComponents()
    }

    override public func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        self.moveVertically()
    }

    override public func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        // Stop video capture (also turns the torch off).
        captureSession.stopRunning()
    }

    // Init UI components needed
    func initUIComponents() {
        if isOrientationPortrait {
            screenHeight = (CGFloat)((SwiftFlutterBarcodeScanPlugin.scanMode == ScanMode.QR.index) ? (screenSize.width * 0.8) : (screenSize.width * 0.5))
        } else {
            screenHeight = (CGFloat)((SwiftFlutterBarcodeScanPlugin.scanMode == ScanMode.QR.index) ? (screenSize.height * 0.6) : (screenSize.height * 0.5))
        }
        self.initBarcodeComponents()
    }

    // Initialize components
    func initBarcodeComponents() {
        let deviceDiscoverySession = AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera], mediaType: AVMediaType.video, position: .back)
        // Get the back-facing camera for capturing videos
        guard let captureDevice = deviceDiscoverySession.devices.first ?? AVCaptureDevice.default(for: .video) else {
            print("flutter_scan_barcode: failed to get the camera device")
            return
        }

        do {
            // Get an instance of the AVCaptureDeviceInput class using the previous device object.
            let input = try AVCaptureDeviceInput(device: captureDevice)

            // Set the input device on the capture session.
            if captureSession.inputs.isEmpty && captureSession.canAddInput(input) {
                captureSession.addInput(input)
            }

            if captureSession.outputs.isEmpty && captureSession.canAddOutput(captureMetadataOutput) {
                captureSession.addOutput(captureMetadataOutput)
            }
            // Set delegate and use the default dispatch queue to execute the call back
            captureMetadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            let available = captureMetadataOutput.availableMetadataObjectTypes
            captureMetadataOutput.metadataObjectTypes = supportedCodeTypes.filter { available.contains($0) }
        } catch {
            // If any error occurs, simply print it out and don't continue any more.
            print("flutter_scan_barcode: \(error)")
            return
        }
        // Initialize the video preview layer and add it as a sublayer to the viewPreview view's layer.
        videoPreviewLayer = AVCaptureVideoPreviewLayer(session: captureSession)
        videoPreviewLayer?.videoGravity = AVLayerVideoGravity.resizeAspectFill
        videoPreviewLayer?.frame = view.layer.bounds

        setVideoPreviewOrientation()

        self.drawUIOverlays {
        }
    }

    func drawUIOverlays(withCompletion processCompletionCallback: () -> Void) {
        guard let previewLayer = videoPreviewLayer else {
            processCompletionCallback()
            return
        }
        let overlayPath = UIBezierPath(rect: view.bounds)

        let transparentPath = UIBezierPath(rect: CGRect(x: xCor, y: yCor, width: self.isOrientationPortrait ? (screenSize.width*0.8) : (screenSize.height*0.8), height: screenHeight))

        overlayPath.append(transparentPath)
        overlayPath.usesEvenOddFillRule = true
        let fillLayer = CAShapeLayer()

        fillLayer.path = overlayPath.cgPath
        fillLayer.fillRule = CAShapeLayerFillRule.evenOdd
        fillLayer.fillColor = UIColor(red: 0, green: 0, blue: 0, alpha: 0.5).cgColor

        previewLayer.layoutSublayers()
        previewLayer.layoutIfNeeded()

        view.layer.addSublayer(previewLayer)

        // Start video capture.
        if !captureSession.isRunning {
            captureSession.startRunning()
        }

        let scanRect = CGRect(x: xCor, y: yCor, width: self.isOrientationPortrait ? (screenSize.width*0.8) : (screenSize.height*0.8), height: screenHeight)

        captureMetadataOutput.rectOfInterest = previewLayer.metadataOutputRectConverted(fromLayerRect: scanRect)

        // Initialize QR Code Frame to highlight the QR code
        let frameView = UIView()
        frameView.frame = CGRect(x: 0, y: 0, width: self.isOrientationPortrait ? (screenSize.width * 0.8) : (screenSize.height * 0.8), height: screenHeight)
        qrCodeFrameView = frameView

        self.view.addSubview(frameView)
        self.view.bringSubviewToFront(frameView)
        frameView.layer.insertSublayer(fillLayer, below: previewLayer)
        self.view.bringSubviewToFront(bottomView)
        self.view.bringSubviewToFront(flashIcon)
        let hasTorch = (captureSession.inputs.first as? AVCaptureDeviceInput)?.device.hasTorch ?? false
        flashIcon.isHidden = !SwiftFlutterBarcodeScanPlugin.isShowFlashIcon || !hasTorch
        frameView.layoutIfNeeded()
        frameView.layoutSubviews()
        frameView.setNeedsUpdateConstraints()
        self.view.bringSubviewToFront(cancelButton)
        self.view.bringSubviewToFront(switchCameraButton)

        setConstraintsForControls()
        self.drawLine()
        processCompletionCallback()
    }

    /// Apply constraints to ui components
    private func setConstraintsForControls() {
        self.view.addSubview(bottomView)
        self.view.addSubview(cancelButton)
        self.view.addSubview(flashIcon)
        self.view.addSubview(switchCameraButton)

        let safeArea = view.safeAreaLayoutGuide

        bottomView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 0).isActive = true
        bottomView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: 0).isActive = true
        bottomView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: 0).isActive = true
        bottomView.topAnchor.constraint(equalTo: safeArea.bottomAnchor, constant: self.isOrientationPortrait ? -100.0 : -70.0).isActive = true

        flashIcon.centerXAnchor.constraint(equalTo: view.centerXAnchor).isActive = true
        flashIcon.bottomAnchor.constraint(equalTo: safeArea.bottomAnchor, constant: -10).isActive = true
        flashIcon.heightAnchor.constraint(equalToConstant: 40.0).isActive = true
        flashIcon.widthAnchor.constraint(equalToConstant: 40.0).isActive = true

        cancelButton.widthAnchor.constraint(equalToConstant: 100.0).isActive = true
        cancelButton.heightAnchor.constraint(equalToConstant: 70.0).isActive = true
        cancelButton.bottomAnchor.constraint(equalTo: safeArea.bottomAnchor, constant: 0).isActive = true
        cancelButton.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor, constant: 0).isActive = true

        // A little bit to the right.
        switchCameraButton.leftAnchor.constraint(equalTo: safeArea.leftAnchor, constant: 10).isActive = true
        switchCameraButton.heightAnchor.constraint(equalToConstant: 70.0).isActive = true
        switchCameraButton.bottomAnchor.constraint(equalTo: safeArea.bottomAnchor, constant: 0).isActive = true
    }

    /// Flash button click event listener
    @objc private func flashButtonClicked() {
        toggleFlash()
    }

    private func flashIconOff() {
        flashIcon.setImage(pluginImage("ic_flash_off"), for: .normal)
    }

    private func flashIconOn() {
        flashIcon.setImage(pluginImage("ic_flash_on"), for: .normal)
    }

    private func setFlashStatus(device: AVCaptureDevice, mode: AVCaptureDevice.TorchMode) {
        guard device.hasTorch else {
            flashIconOff()
            return
        }

        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }

            if mode == .off {
                device.torchMode = AVCaptureDevice.TorchMode.off
                flashIconOff()
            } else {
                // Treat .auto & .on equally.
                try device.setTorchModeOn(level: 1.0)
                flashIconOn()
            }
        } catch {
            print("flutter_scan_barcode: \(error)")
        }
    }

    /// Toggle flash and change flash icon
    func toggleFlash() {
        guard let device = getCaptureDeviceFromCurrentSession(session: captureSession) else {
            flashIconOff()
            return
        }
        setFlashStatus(device: device, mode: device.torchMode == .off ? .on : .off)
    }

    /// Cancel button click event listener
    @objc private func cancelButtonClicked() {
        guard !hasDeliveredResult else { return }
        hasDeliveredResult = true
        if SwiftFlutterBarcodeScanPlugin.isContinuousScan {
            self.dismiss(animated: true, completion: {
                SwiftFlutterBarcodeScanPlugin.onBarcodeScanReceiver(barcode: SwiftFlutterBarcodeScanPlugin.cancelValue)
            })
        } else {
            let delegate = self.delegate
            self.dismiss(animated: true, completion: {
                delegate?.userDidScanWith(barcode: SwiftFlutterBarcodeScanPlugin.cancelValue)
            })
        }
    }

    /// Switch camera button click event listener
    @objc private func switchCameraButtonClicked() {
        // Get the current active input.
        guard let currentInput = captureSession.inputs.first as? AVCaptureDeviceInput else { return }
        let newPosition = getInversePosition(position: currentInput.device.position)
        guard let device = getCaptureDeviceByPosition(position: newPosition) else { return }
        do {
            let newInput = try AVCaptureDeviceInput(device: device)
            // Replace current input with the new one.
            captureSession.beginConfiguration()
            captureSession.removeInput(currentInput)
            if captureSession.canAddInput(newInput) {
                captureSession.addInput(newInput)
            } else {
                captureSession.addInput(currentInput)
            }
            captureSession.commitConfiguration()
            // Disable flash by default
            setFlashStatus(device: device, mode: .off)
            flashIcon.isHidden = !SwiftFlutterBarcodeScanPlugin.isShowFlashIcon || !device.hasTorch
        } catch let error {
            print("flutter_scan_barcode: \(error)")
            return
        }
    }

    private func getCaptureDeviceFromCurrentSession(session: AVCaptureSession) -> AVCaptureDevice? {
        // Get the current active input.
        guard let currentInput = session.inputs.first as? AVCaptureDeviceInput else { return nil }
        return currentInput.device
    }

    private func getCaptureDeviceByPosition(position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        let devices = AVCaptureDevice.DiscoverySession(deviceTypes: [ .builtInWideAngleCamera ], mediaType: AVMediaType.video, position: .unspecified).devices
        return devices.first { $0.position == position }
    }

    private func getInversePosition(position: AVCaptureDevice.Position) -> AVCaptureDevice.Position {
        if position == .back {
            return AVCaptureDevice.Position.front
        }
        // Fall back to camera in the back.
        return AVCaptureDevice.Position.back
    }

    /// Draw scan line
    private func drawLine() {
        self.view.addSubview(scanLine)
        scanLine.backgroundColor = hexStringToUIColor(hex: SwiftFlutterBarcodeScanPlugin.lineColor)
        scanlineRect = CGRect(x: xCor, y: yCor, width: self.isOrientationPortrait ? (screenSize.width*0.8) : (screenSize.height*0.8), height: 2)

        scanlineStartY = yCor

        var stopY: CGFloat

        if SwiftFlutterBarcodeScanPlugin.scanMode == ScanMode.QR.index {
            let w = self.isOrientationPortrait ? (screenSize.width*0.8) : (screenSize.height*0.6)
            stopY = (yCor + w)
        } else {
            let w = self.isOrientationPortrait ? (screenSize.width * 0.5) : (screenSize.height * 0.5)
            stopY = (yCor + w)
        }
        scanlineStopY = stopY
    }

    /// Animate scan line vertically
    private func moveVertically() {
        scanLine.frame = scanlineRect
        scanLine.center = CGPoint(x: scanLine.center.x, y: scanlineStartY)
        scanLine.isHidden = false
        UIView.animate(withDuration: 2.0, delay: 0.0, options: [.repeat, .autoreverse, .beginFromCurrentState], animations: { [weak self] in
            guard let self = self else { return }
            self.scanLine.center = CGPoint(x: self.scanLine.center.x, y: self.scanlineStopY)
        }, completion: nil)
    }

    /// True when the interface is in portrait.
    var isPortraitOrientation: Bool {
        if UIDevice.current.orientation.isValidInterfaceOrientation {
            return UIDevice.current.orientation.isPortrait
        }
        let scene = view.window?.windowScene
            ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return scene?.interfaceOrientation.isPortrait ?? true
    }

    fileprivate func deliver(value: String) {
        if SwiftFlutterBarcodeScanPlugin.isContinuousScan {
            let now = Date()
            defer {
                lastScannedValue = value
                lastScannedAt = now
            }
            if value == lastScannedValue && now.timeIntervalSince(lastScannedAt) < duplicateInterval {
                return
            }
            SwiftFlutterBarcodeScanPlugin.onBarcodeScanReceiver(barcode: value)
            return
        }

        guard !hasDeliveredResult, presentedViewController == nil else { return }
        hasDeliveredResult = true
        let delegate = self.delegate
        self.dismiss(animated: true, completion: {
            delegate?.userDidScanWith(barcode: value)
        })
    }
}

/// Extension for view controller
extension BarcodeScannerViewController: AVCaptureMetadataOutputObjectsDelegate {
    public func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard let metadataObj = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let value = metadataObj.stringValue, !value.isEmpty else {
            return
        }
        deliver(value: normalizeBarcode(value, type: metadataObj.type))
    }
}

// Handle auto rotation
extension BarcodeScannerViewController {
    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: nil) { [weak self] _ in
            self?.updateUIAfterRotation(size: size)
        }
    }

    func updateUIAfterRotation(size: CGSize) {
        self.isOrientationPortrait = size.height >= size.width
        self.screenSize = CGRect(origin: .zero, size: size)

        if self.isOrientationPortrait {
            self.screenHeight = (CGFloat)((SwiftFlutterBarcodeScanPlugin.scanMode == ScanMode.QR.index) ? (self.screenSize.width * 0.8) : (self.screenSize.width * 0.5))
        } else {
            self.screenHeight = (CGFloat)((SwiftFlutterBarcodeScanPlugin.scanMode == ScanMode.QR.index) ? (self.screenSize.height * 0.6) : (self.screenSize.height * 0.5))
        }

        self.videoPreviewLayer?.frame = self.view.layer.bounds

        self.setVideoPreviewOrientation()
        self.xCor = self.isOrientationPortrait ? (self.screenSize.width - (self.screenSize.width*0.8))/2 :
            (self.screenSize.width - (self.screenSize.width*0.6))/2

        self.yCor = self.isOrientationPortrait ? (self.screenSize.height - (self.screenSize.width*0.8))/2 :
            (self.screenSize.height - (self.screenSize.height*0.8))/2

        self.videoPreviewLayer?.layoutIfNeeded()
        self.removeAllViews {
            self.drawUIOverlays {
                self.moveVertically()
            }
        }
    }

    // Set video preview orientation
    func setVideoPreviewOrientation() {
        guard let connection = self.videoPreviewLayer?.connection, connection.isVideoOrientationSupported else { return }
        let interfaceOrientation = view.window?.windowScene?.interfaceOrientation
        switch interfaceOrientation {
        case .some(.portraitUpsideDown):
            connection.videoOrientation = .portraitUpsideDown
        case .some(.landscapeLeft):
            connection.videoOrientation = .landscapeLeft
        case .some(.landscapeRight):
            connection.videoOrientation = .landscapeRight
        default:
            switch UIDevice.current.orientation {
            case .portraitUpsideDown:
                connection.videoOrientation = .portraitUpsideDown
            case .landscapeLeft:
                connection.videoOrientation = .landscapeRight
            case .landscapeRight:
                connection.videoOrientation = .landscapeLeft
            default:
                connection.videoOrientation = .portrait
            }
        }
    }

    /// Remove all subviews from superviews
    func removeAllViews(withCompletion processCompletionCallback: () -> Void) {
        for view in self.view.subviews {
            view.removeFromSuperview()
        }
        processCompletionCallback()
    }
}

/// Convert hex string (#RRGGBB or #AARRGGBB) to UIColor
func hexStringToUIColor(hex: String) -> UIColor {
    var cString: String = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

    if cString.hasPrefix("#") {
        cString.remove(at: cString.startIndex)
    }

    if cString.count != 6 && cString.count != 8 {
        return UIColor.gray
    }

    var rgbaValue: UInt64 = 0

    if !Scanner(string: cString).scanHexInt64(&rgbaValue) {
        return UIColor.gray
    }

    var aValue: CGFloat = 1.0
    if cString.count == 8 {
        aValue = CGFloat((rgbaValue & 0xFF000000) >> 24) / 255.0
    }

    let rValue: CGFloat = CGFloat((rgbaValue & 0x00FF0000) >> 16) / 255.0
    let gValue: CGFloat = CGFloat((rgbaValue & 0x0000FF00) >> 8) / 255.0
    let bValue: CGFloat = CGFloat(rgbaValue & 0x000000FF) / 255.0

    return UIColor(
        red: rValue,
        green: gValue,
        blue: bValue,
        alpha: aValue
    )
}
