// swift-tools-version: 5.9
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "shared_sqlite_http_sync",
    platforms: [
        .iOS("13.0")
    ],
    products: [
        .library(name: "shared-sqlite-http-sync", targets: ["shared_sqlite_http_sync"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(name: "shared_sqlite_ios", path: "../shared_sqlite_ios")
    ],
    targets: [
        .target(
            name: "shared_sqlite_http_sync",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "shared-sqlite-ios", package: "shared_sqlite_ios")
            ],
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        )
    ]
)
