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
            url: "https://github.com/Provenance-Emu/Core-ProSystem/releases/download/v0.1.0/libprosystem.xcframework.zip",
            checksum: "50d10b29192c4672a05a901dbc128aa4712be63c99f1c939446fb9f46c6f1045"
        )
    ]
)
