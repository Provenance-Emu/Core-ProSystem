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
            checksum: "aeb94bb402f3544bbe2a72495fd47ec81947ad11a07862dcfdd3c0870f94c51e"
        )
    ]
)
