// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "LocalPackage",
    products: [
        .library(
            name: "LocalPackageTarget",
            targets: ["LocalPackageTarget"])
    ],
    dependencies: [
        .package(path: "../LocalPackageDependency")
    ],
    targets: [
        .target(
            name: "LocalPackageTarget",
            dependencies: ["LocalPackageDependency"])
    ]
)
