// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "flutter_scan_barcode",
    platforms: [
        .iOS("13.0")
    ],
    products: [
        .library(name: "flutter-scan-barcode", targets: ["flutter_scan_barcode"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "flutter_scan_barcode",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy"),
                .process("Resources"),
            ]
        )
    ]
)
