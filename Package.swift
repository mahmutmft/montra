// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "MontraDomain",
    products: [.library(name: "MontraDomain", targets: ["MontraDomain"])],
    targets: [
        .target(name: "MontraDomain"),
        .testTarget(name: "MontraDomainTests", dependencies: ["MontraDomain"]),
    ]
)
