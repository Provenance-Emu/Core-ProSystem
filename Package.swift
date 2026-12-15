// swift-tools-version:6.0
import PackageDescription

// Release manifest. Each release's tag points this at that release's archive and
// checksum (on a commit that sits on no branch), so depend on a version tag, not on
// a branch.
let package = Package(
    name: "Core-ProSystem",
    platforms: [.iOS(.v17), .tvOS(.v17), .macOS(.v14), .macCatalyst(.v17), .visionOS(.v1), .watchOS(.v9)],
    products: [.library(name: "libprosystem", targets: ["libprosystem"])],
    targets: [
        .binaryTarget(
            name: "libprosystem",
            url: "https://github.com/Provenance-Emu/Core-ProSystem/releases/download/v0.1.1/libprosystem.xcframework.zip",
            checksum: "dfd6ab71fbec8d36ba7614343e840f1cd288864fe22cd5b4422b5452959cb869"
        )
    ]
)
