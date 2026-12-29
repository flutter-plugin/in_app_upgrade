// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "in_app_upgrade",
    platforms: [.iOS("13.0")],
    products: [
        .library(name: "in-app-upgrade", targets: ["in_app_upgrade"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework")
    ],
    targets: [
        .target(
            name: "in_app_upgrade",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework")
            ]
        )
    ]
)
