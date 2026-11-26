#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint flutter_scan_barcode.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'flutter_scan_barcode'
  s.version          = '0.1.0'
  s.summary          = 'Flutter plugin to scan barcodes and QR codes on Android and iOS.'
  s.description      = <<-DESC
Flutter plugin to scan barcodes and QR codes with the device camera on Android and iOS.
                       DESC
  s.homepage         = 'https://github.com/jhonathanqz/flutter_scan_barcode'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Jhonathan Queiroz' => 'jhonathanqz011@gmail.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'flutter_scan_barcode/Sources/flutter_scan_barcode/**/*.swift'
  s.resources        = 'flutter_scan_barcode/Sources/flutter_scan_barcode/Resources/*.png'
  s.resource_bundles = { 'flutter_scan_barcode_privacy' => ['flutter_scan_barcode/Sources/flutter_scan_barcode/PrivacyInfo.xcprivacy'] }
  s.dependency 'Flutter'
  s.platform = :ios, '13.0'
  s.frameworks = 'AVFoundation'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
