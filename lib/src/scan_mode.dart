// The value names are part of the public API since 0.0.1.
// ignore_for_file: constant_identifier_names

/// Shape of the scan window shown by the native scanner.
///
/// The mode only changes the overlay drawn over the camera preview. On both
/// platforms every supported symbology (QR, Data Matrix, Aztec, PDF417, EAN,
/// UPC, Code 39/93/128, ITF, ...) is detected regardless of the mode.
enum ScanMode {
  /// Square window, best for QR codes and other 2D codes.
  QR,

  /// Wide and short window, best for 1D (linear) barcodes.
  BARCODE,

  /// Platform default. Currently the same as [QR].
  DEFAULT,
}
