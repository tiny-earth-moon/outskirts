// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "LocalPackageDependency",
    products: [
        .library(
            name: "LocalPackageDependency",
            targets: ["LocalPackageDependency"])
    ],
    targets: [
        .target(
            name: "LocalPackageDependency",
            dependencies: [])
    ]
)
