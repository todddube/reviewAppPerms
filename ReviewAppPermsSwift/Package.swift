// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ReviewAppPerms",
    platforms: [
        .macOS(.v13)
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
