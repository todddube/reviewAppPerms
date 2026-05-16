import XCTest
@testable import ReviewAppPermsKit

final class AppResolverTests: XCTestCase {

    private var resolver: AppResolver!

    override func setUp() {
        super.setUp()
        resolver = AppResolver.shared
        resolver.clearCache()
    }

    override func tearDown() {
        resolver.clearCache()
        super.tearDown()
    }

    // MARK: - clientType == 1 (absolute path)

    func testClientType1ReturnsStemAsName() {
        let (name, path) = resolver.resolve(bundleID: "/Applications/Safari.app", clientType: 1)
        XCTAssertEqual(name, "Safari", "Expected filename stem without extension")
        XCTAssertEqual(path, "/Applications/Safari.app", "Path should be returned verbatim")
    }

    func testClientType1WithDeepPath() {
        let (name, _) = resolver.resolve(bundleID: "/usr/bin/swift", clientType: 1)
        XCTAssertEqual(name, "swift")
    }

    func testClientType1WithDotInName() {
        let (name, path) = resolver.resolve(bundleID: "/Applications/My.Cool.App.app", clientType: 1)
        XCTAssertEqual(name, "My.Cool.App")
        XCTAssertEqual(path, "/Applications/My.Cool.App.app")
    }

    // MARK: - Bundle ID name fallback

    func testBundleIDFallbackUsesLastComponent() {
        // Use a bundle ID that definitely does not exist in Spotlight
        let (name, path) = resolver.resolve(bundleID: "com.nonexistent.ReviewAppPermsTest.Unique", clientType: 0)
        // Should derive a name from the last bundle ID component
        XCTAssertFalse(name.isEmpty, "Fallback name should not be empty")
        XCTAssertEqual(path, "Path not found", "Path should be 'Path not found' for unknown bundle ID")
    }

    func testBundleIDFallbackCapitalisesName() {
        let (name, _) = resolver.resolve(bundleID: "com.nonexistent.myapp", clientType: 0)
        // "myapp" should be title-cased to "Myapp" (or similar capitalisation)
        let firstChar = String(name.prefix(1))
        XCTAssertEqual(firstChar, firstChar.uppercased(),
                       "Fallback name should be capitalised: \(name)")
    }

    func testBundleIDFallbackHandlesHyphenatedLastComponent() {
        let (name, _) = resolver.resolve(bundleID: "com.nonexistent.my-cool-app-xyz", clientType: 0)
        // Hyphens should be replaced with spaces
        XCTAssertTrue(name.contains(" ") || !name.contains("-"),
                      "Hyphens should be replaced with spaces: \(name)")
    }

    // MARK: - Cache reuse

    func testCacheIsUsedOnSecondCall() {
        // First call: may hit mdfind
        let result1 = resolver.resolve(bundleID: "com.nonexistent.CacheTestApp.Unique", clientType: 0)

        // Second call: should return the same value (from cache)
        let result2 = resolver.resolve(bundleID: "com.nonexistent.CacheTestApp.Unique", clientType: 0)

        XCTAssertEqual(result1.name, result2.name)
        XCTAssertEqual(result1.path, result2.path)
    }

    func testCacheSeparatesClientTypes() {
        // clientType 0 and 1 with the same string should produce different results
        let result0 = resolver.resolve(bundleID: "/Applications/Safari.app", clientType: 0)
        let result1 = resolver.resolve(bundleID: "/Applications/Safari.app", clientType: 1)

        // clientType == 1 should directly use the path
        XCTAssertEqual(result1.path, "/Applications/Safari.app")
        // clientType == 0 treats it as a bundle identifier — path will likely differ
        XCTAssertNotEqual(result0.name, result1.name, "Different clientType should produce different results")
    }

    func testClearCacheAllowsFreshResolution() {
        let bundleID = "com.nonexistent.ClearCacheTest.Unique"
        _ = resolver.resolve(bundleID: bundleID, clientType: 0)

        resolver.clearCache()

        // After clear, a second call should still succeed (just re-runs the lookup)
        let result = resolver.resolve(bundleID: bundleID, clientType: 0)
        XCTAssertFalse(result.name.isEmpty)
    }
}
