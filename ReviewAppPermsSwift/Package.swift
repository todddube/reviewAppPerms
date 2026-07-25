// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ReviewAppPerms",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .library(
            name: "ReviewAppPerms",
            targets: ["ReviewAppPerms"]
        ),
        .executable(
            name: "ReviewAppPermsApp",
            targets: ["ReviewAppPermsApp"]
        ),
    ],
    targets: [
        .target(
            name: "ReviewAppPerms",
            dependencies: [],
            path: "Sources/ReviewAppPerms",
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .executableTarget(
            name: "ReviewAppPermsApp",
            dependencies: ["ReviewAppPerms"],
            path: "Sources/ReviewAppPermsApp"
        ),
        .testTarget(
            name: "ReviewAppPermsTests",
            dependencies: ["ReviewAppPerms"],
            path: "Tests/ReviewAppPermsTests"
        ),
    ]
)
