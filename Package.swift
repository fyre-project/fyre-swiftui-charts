// swift-tools-version: 6.4

import Foundation
import PackageDescription

/// To work on both at once: `FYRE_SWIFTUI=../fyre-swiftui swift test`
let client: Package.Dependency = if let folder = ProcessInfo.processInfo.environment["FYRE_SWIFTUI"] {
    .package(name: "fyre-swiftui", path: folder)
} else {
    .package(url: "https://github.com/fyre-project/fyre-swiftui", branch: "main")
}

let package = Package(
    name: "fyre-swiftui-charts",
    platforms: [.iOS(.v26), .macOS(.v26), .tvOS(.v26), .watchOS(.v26), .visionOS(.v26)],
    products: [
        .library(name: "FyreCharts", targets: ["FyreCharts"]),
    ],
    dependencies: [client],
    targets: [
        .target(
            name: "FyreCharts",
            dependencies: [
                .product(name: "FyreBridge", package: "fyre-swiftui"),
                .product(name: "FyreSwiftUI", package: "fyre-swiftui"),
            ]
        ),
        .testTarget(
            name: "FyreChartsTests",
            dependencies: [
                "FyreCharts",
                .product(name: "FyreBridge", package: "fyre-swiftui"),
                .product(name: "FyreCraneMock", package: "fyre-swiftui"),
                .product(name: "FyreSwiftUI", package: "fyre-swiftui"),
                .product(name: "FyreTestSupport", package: "fyre-swiftui"),
            ]
        ),
    ]
)
