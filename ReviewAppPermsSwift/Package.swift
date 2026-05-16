// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ReviewAppPerms",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "ReviewAppPermsKit",
            targets: ["ReviewAppPermsKit"]
        ),
        .executable(
            name: "ReviewAppPerms",
            targets: ["ReviewAppPerms"]
        ),
    ],
    targets: [
        .target(
            name: "ReviewAppPermsKit",
            dependencies: [],
            path: "Sources/ReviewAppPermsKit",
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .executableTarget(
            name: "ReviewAppPerms",
            dependencies: ["ReviewAppPermsKit"],
            path: "Sources/ReviewAppPerms",
            exclude: ["Resources/Info.plist"]
        ),
        .testTarget(
            name: "ReviewAppPermsTests",
            dependencies: ["ReviewAppPermsKit"],
            path: "Tests/ReviewAppPermsTests"
        ),
    ]
)
