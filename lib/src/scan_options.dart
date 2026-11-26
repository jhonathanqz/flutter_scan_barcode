import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'scan_mode.dart';

/// Appearance and behaviour of the native scanner screen.
@immutable
class ScanOptions {
  /// Creates scanner options.
  ///
  /// [lineColor] is a hex color string in `#RRGGBB` or `#AARRGGBB` format.
  /// Use [ScanOptions.hexFromColor] to convert a [Color]. Invalid values fall
  /// back to a platform default color.
  const ScanOptions({
    this.lineColor = defaultLineColor,
    this.cancelButtonText = defaultCancelButtonText,
    this.showFlashIcon = true,
    this.scanMode = ScanMode.DEFAULT,
  });

  /// Default color of the animated scan line.
  static const String defaultLineColor = '#ff6666';

  /// Default label of the cancel button.
  static const String defaultCancelButtonText = 'Cancel';

  /// Color of the animated scan line, as `#RRGGBB` or `#AARRGGBB`.
  final String lineColor;

  /// Label of the button that closes the scanner. Empty values fall back to
  /// [defaultCancelButtonText].
  final String cancelButtonText;

  /// Whether to show the flashlight (torch) toggle. The button is hidden on
  /// devices without a torch.
  final bool showFlashIcon;

  /// Shape of the scan window. See [ScanMode].
  final ScanMode scanMode;

  /// Converts [color] to the `#AARRGGBB` format expected by [lineColor].
  static String hexFromColor(Color color) =>
      '#${color.toARGB32().toRadixString(16).padLeft(8, '0')}';

  /// Returns a copy of these options with the given fields replaced.
  ScanOptions copyWith({
    String? lineColor,
    String? cancelButtonText,
    bool? showFlashIcon,
    ScanMode? scanMode,
  }) {
    return ScanOptions(
      lineColor: lineColor ?? this.lineColor,
      cancelButtonText: cancelButtonText ?? this.cancelButtonText,
      showFlashIcon: showFlashIcon ?? this.showFlashIcon,
      scanMode: scanMode ?? this.scanMode,
    );
  }

  /// Arguments sent over the method channel.
  Map<String, Object?> toMap({required bool isContinuousScan}) {
    return <String, Object?>{
      'lineColor': lineColor.trim().isEmpty ? defaultLineColor : lineColor,
      'cancelButtonText': cancelButtonText.trim().isEmpty
          ? defaultCancelButtonText
          : cancelButtonText,
      'isShowFlashIcon': showFlashIcon,
      'isContinuousScan': isContinuousScan,
      'scanMode': scanMode.index,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScanOptions &&
          other.lineColor == lineColor &&
          other.cancelButtonText == cancelButtonText &&
          other.showFlashIcon == showFlashIcon &&
          other.scanMode == scanMode;

  @override
  int get hashCode =>
      Object.hash(lineColor, cancelButtonText, showFlashIcon, scanMode);

  @override
  String toString() =>
      'ScanOptions(lineColor: $lineColor, cancelButtonText: $cancelButtonText, '
      'showFlashIcon: $showFlashIcon, scanMode: $scanMode)';
}
