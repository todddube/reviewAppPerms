import XCTest
@testable import ReviewAppPermsKit

final class PermissionCacheTests: XCTestCase {

    private var cache: PermissionCache!

    override func setUp() {
        super.setUp()
        cache = PermissionCache.shared
        cache.invalidate() // start each test with a clean slate
    }

    override func tearDown() {
        cache.invalidate()
        super.tearDown()
    }

    // MARK: - Helpers

    private func makeSamplePermissions() -> [Permission] {
        [
            Permission(
                serviceKey:   "kTCCServiceCamera",
                serviceName:  "Camera",
                serviceIcon:  "📷",
                bundleID:     "com.example.TestApp",
                appName:      "Test App",
                appPath:      "/Applications/TestApp.app",
                authValue:    2,
                authReason:   4,
                lastModified: 1_700_000_000,
                source:       "User",
                clientType:   0
            ),
            Permission(
                serviceKey:   "kTCCServiceMicrophone",
                serviceName:  "Microphone",
                serviceIcon:  "🎤",
                bundleID:     "com.example.AnotherApp",
                appName:      "Another App",
                appPath:      "/Applications/AnotherApp.app",
                authValue:    0,
                authReason:   4,
                lastModified: 1_700_001_000,
                source:       "System",
                clientType:   0
            ),
        ]
    }

    // MARK: - Save + Load roundtrip

    func testSaveAndLoadRoundtrip() throws {
        let permissions = makeSamplePermissions()
        let errors = ["Test warning message"]
        let now = Date()

        cache.save(permissions: permissions, errors: errors, fetchedAt: now)

        let loaded = try XCTUnwrap(cache.load())
        XCTAssertEqual(loaded.permissions.count, permissions.count)
        XCTAssertEqual(loaded.errors, errors)
        XCTAssertEqual(loaded.permissions[0].bundleID, "com.example.TestApp")
        XCTAssertEqual(loaded.permissions[1].bundleID, "com.example.AnotherApp")
    }

    func testSaveAndLoadPreservesAllFields() throws {
        let original = makeSamplePermissions()[0]
        cache.save(permissions: [original], errors: [], fetchedAt: Date())

        let loaded = try XCTUnwrap(cache.load())
        let restored = loaded.permissions[0]

        XCTAssertEqual(restored.serviceKey,   original.serviceKey)
        XCTAssertEqual(restored.serviceName,  original.serviceName)
        XCTAssertEqual(restored.serviceIcon,  original.serviceIcon)
        XCTAssertEqual(restored.bundleID,     original.bundleID)
        XCTAssertEqual(restored.appName,      original.appName)
        XCTAssertEqual(restored.appPath,      original.appPath)
        XCTAssertEqual(restored.authValue,    original.authValue)
        XCTAssertEqual(restored.authReason,   original.authReason)
        XCTAssertEqual(restored.lastModified, original.lastModified)
        XCTAssertEqual(restored.source,       original.source)
        XCTAssertEqual(restored.clientType,   original.clientType)
    }

    // MARK: - TTL / freshness

    func testFreshCacheIsFresh() throws {
        cache.save(permissions: makeSamplePermissions(), errors: [], fetchedAt: Date())
        let loaded = try XCTUnwrap(cache.load())
        XCTAssertTrue(loaded.isFresh, "Cache saved just now should be fresh")
    }

    func testStaleCacheIsNotFresh() throws {
        // Save with a timestamp that is definitely older than 5 minutes (301 seconds)
        let oldDate = Date(timeIntervalSinceNow: -301)
        cache.save(permissions: makeSamplePermissions(), errors: [], fetchedAt: oldDate)

        let loaded = try XCTUnwrap(cache.load())
        XCTAssertFalse(loaded.isFresh, "Cache saved 301 seconds ago should not be fresh")
    }

    func testStaleCacheStillReturnsData() throws {
        let oldDate = Date(timeIntervalSinceNow: -400)
        cache.save(permissions: makeSamplePermissions(), errors: [], fetchedAt: oldDate)

        let loaded = try XCTUnwrap(cache.load())
        // Even stale, the data should be readable
        XCTAssertEqual(loaded.permissions.count, 2)
    }

    // MARK: - invalidate

    func testInvalidateClearsCache() {
        cache.save(permissions: makeSamplePermissions(), errors: [], fetchedAt: Date())
        cache.invalidate()
        XCTAssertNil(cache.load(), "After invalidate(), load() should return nil")
    }

    // MARK: - Missing cache

    func testLoadReturnNilWhenNoCache() {
        // setUp already calls invalidate()
        XCTAssertNil(cache.load(), "load() should return nil when no cache file exists")
    }

    // MARK: - Empty permissions

    func testSaveAndLoadEmptyPermissions() throws {
        cache.save(permissions: [], errors: [], fetchedAt: Date())
        let loaded = try XCTUnwrap(cache.load())
        XCTAssertTrue(loaded.permissions.isEmpty)
        XCTAssertTrue(loaded.errors.isEmpty)
    }
}
