/// Error codes used in the `PlatformException`s thrown by
/// `FlutterBarcodeScan.scan` and emitted by `FlutterBarcodeScan.scanStream`.
abstract final class ScanErrorCode {
  /// The user denied (or previously denied) camera access.
  static const String permissionDenied = 'PERMISSION_DENIED';

  /// The device has no usable camera or the camera could not be started.
  static const String cameraUnavailable = 'CAMERA_UNAVAILABLE';

  /// A single scan is already in progress.
  static const String alreadyActive = 'ALREADY_ACTIVE';

  /// There is no foreground Activity (Android) or view controller (iOS) to
  /// present the scanner from.
  static const String noActivity = 'NO_ACTIVITY';

  /// The native side received invalid arguments.
  static const String invalidArguments = 'INVALID_ARGUMENTS';

  /// The native scanner could not be started for another reason.
  static const String scanFailed = 'SCAN_FAILED';
}
