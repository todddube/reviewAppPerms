import XCTest
@testable import ReviewAppPermsKit

final class PermissionTests: XCTestCase {

    // MARK: - Helpers

    private func makePermission(
        serviceKey: String = "kTCCServiceCamera",
        bundleID: String = "com.example.App",
        appPath: String = "/Applications/Safari.app",
        authValue: Int = 2,
        clientType: Int = 0,
        source: String = "User",
        lastModified: Int = 1_700_000_000
    ) -> Permission {
        Permission(
            serviceKey:   serviceKey,
            serviceName:  "Camera",
            serviceIcon:  "📷",
            bundleID:     bundleID,
            appName:      "Example App",
            appPath:      appPath,
            authValue:    authValue,
            authReason:   4,
            lastModified: lastModified,
            source:       source,
            clientType:   clientType
        )
    }

    // MARK: - isPathValid

    func testIsPathValidReturnsTrueForExistingPath() {
        // /Applications exists on every macOS system
        let perm = makePermission(appPath: "/Applications")
        XCTAssertTrue(perm.isPathValid)
    }

    func testIsPathValidReturnsFalseForNonexistentPath() {
        let perm = makePermission(appPath: "/Applications/NonExistentApp_12345.app")
        XCTAssertFalse(perm.isPathValid)
    }

    func testIsPathValidReturnsFalseForPathNotFound() {
        let perm = makePermission(appPath: "Path not found")
        XCTAssertFalse(perm.isPathValid)
    }

    func testIsPathValidReturnsFalseForEmptyPath() {
        let perm = makePermission(appPath: "")
        XCTAssertFalse(perm.isPathValid)
    }

    func testIsPathValidReturnsFalseForUnknownLiteral() {
        let perm = makePermission(appPath: "Unknown")
        XCTAssertFalse(perm.isPathValid)
    }

    func testIsPathValidClientType1UsesAbsoluteBundleIDPath() {
        // When clientType == 1 the bundleID field is treated as an absolute path
        let perm = makePermission(bundleID: "/usr/bin/true", clientType: 1)
        XCTAssertTrue(perm.isPathValid)
    }

    func testIsPathValidClientType1ReturnsFalseForMissingPath() {
        let perm = makePermission(bundleID: "/nonexistent/path/app", clientType: 1)
        XCTAssertFalse(perm.isPathValid)
    }

    // MARK: - authStatus

    func testAuthStatusDenied() {
        let perm = makePermission(authValue: 0)
        XCTAssertEqual(perm.authStatus, .denied)
    }

    func testAuthStatusAllowed() {
        let perm = makePermission(authValue: 2)
        XCTAssertEqual(perm.authStatus, .allowed)
    }

    func testAuthStatusLimited() {
        let perm = makePermission(authValue: 3)
        XCTAssertEqual(perm.authStatus, .limited)
    }

    func testAuthStatusUnknown() {
        let perm = makePermission(authValue: -1)
        XCTAssertEqual(perm.authStatus, .unknown)
    }

    func testAuthStatusUnknownForArbitraryValue() {
        let perm = makePermission(authValue: 99)
        XCTAssertEqual(perm.authStatus, .unknown)
    }

    // MARK: - modifiedString

    func testModifiedStringForKnownTimestamp() {
        // Unix timestamp 0 == 1970-01-01 00:00 UTC; local TZ shifts it, so just check non-empty
        let perm = makePermission(lastModified: 1_700_000_000) // Nov 14 2023
        let str = perm.modifiedString
        XCTAssertFalse(str.isEmpty)
        XCTAssertNotEqual(str, "—")
        // Should match yyyy-MM-dd HH:mm pattern
        let regex = try! NSRegularExpression(pattern: #"^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$"#)
        let range = NSRange(str.startIndex..., in: str)
        XCTAssertNotNil(regex.firstMatch(in: str, range: range), "Expected format yyyy-MM-dd HH:mm, got: \(str)")
    }

    func testModifiedStringForZeroTimestamp() {
        let perm = makePermission(lastModified: 0)
        XCTAssertEqual(perm.modifiedString, "—")
    }

    // MARK: - rowKey

    func testRowKeyContainsAllComponents() {
        let perm = makePermission(serviceKey: "kTCCServiceCamera", bundleID: "com.example.App", source: "User")
        XCTAssertTrue(perm.rowKey.contains("kTCCServiceCamera"))
        XCTAssertTrue(perm.rowKey.contains("com.example.App"))
        XCTAssertTrue(perm.rowKey.contains("User"))
    }

    func testRowKeyIsUniqueForDifferentSources() {
        let userPerm = makePermission(source: "User")
        let sysPerm  = makePermission(source: "System")
        XCTAssertNotEqual(userPerm.rowKey, sysPerm.rowKey)
    }

    func testRowKeyIsUniqueForDifferentServices() {
        let cam = makePermission(serviceKey: "kTCCServiceCamera")
        let mic = makePermission(serviceKey: "kTCCServiceMicrophone")
        XCTAssertNotEqual(cam.rowKey, mic.rowKey)
    }

    func testRowKeyIsUniqueForDifferentBundleIDs() {
        let p1 = makePermission(bundleID: "com.a.App")
        let p2 = makePermission(bundleID: "com.b.App")
        XCTAssertNotEqual(p1.rowKey, p2.rowKey)
    }

    func testIDMatchesRowKey() {
        let perm = makePermission()
        XCTAssertEqual(perm.id, perm.rowKey)
    }

    // MARK: - tccutilService

    func testTccutilServiceKnownKey() {
        let perm = makePermission(serviceKey: "kTCCServiceCamera")
        XCTAssertEqual(perm.tccutilService, "Camera")
    }

    func testTccutilServiceFullDiskAccess() {
        let perm = makePermission(serviceKey: "kTCCServiceFullDiskAccess")
        XCTAssertEqual(perm.tccutilService, "SystemPolicyAllFiles")
    }

    func testTccutilServiceUnknownKeyReturnsNil() {
        let perm = makePermission(serviceKey: "kTCCServiceUnknownXYZ")
        XCTAssertNil(perm.tccutilService)
    }

    // MARK: - settingsURL

    func testSettingsURLKnownKey() {
        let perm = makePermission(serviceKey: "kTCCServiceCamera")
        let url = perm.settingsURL
        XCTAssertNotNil(url)
        XCTAssertTrue(url!.absoluteString.contains("Privacy_Camera"))
    }

    func testSettingsURLUnknownKeyReturnsNil() {
        let perm = makePermission(serviceKey: "kTCCServiceUnknownXYZ")
        XCTAssertNil(perm.settingsURL)
    }

    func testSettingsURLScheme() {
        let perm = makePermission(serviceKey: "kTCCServiceMicrophone")
        XCTAssertEqual(perm.settingsURL?.scheme, "x-apple.systempreferences")
    }
}
