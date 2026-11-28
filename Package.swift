// swift-tools-version: 5.9
import PackageDescription

// Foundation-only accounting rules can also run on hosts without an iOS SDK.
let package = Package(
    name: "WalletCore",
    products: [.library(name: "WalletCore", targets: ["WalletCore"])],
    targets: [
        .target(name: "WalletCore", path: "WorldWallet/Core"),
        .testTarget(name: "WalletCoreTests", dependencies: ["WalletCore"], path: "WorldWallet/Tests/Core")
    ]
)
