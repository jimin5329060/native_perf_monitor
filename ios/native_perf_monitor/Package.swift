// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
  name: "native_perf_monitor",
  platforms: [
    .iOS("13.0")
  ],
  products: [
    // 插件名含下划线，library 名必须用中划线版本
    .library(name: "native-perf-monitor", targets: ["native_perf_monitor"])
  ],
  dependencies: [
    .package(name: "FlutterFramework", path: "../FlutterFramework")
  ],
  targets: [
    .target(
      name: "native_perf_monitor",
      dependencies: [
        .product(name: "FlutterFramework", package: "FlutterFramework")
      ],
      resources: [
        .process("PrivacyInfo.xcprivacy")
      ]
    )
  ]
)
