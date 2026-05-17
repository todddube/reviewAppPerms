import XCTest
@testable import ReviewAppPerms

@MainActor
final class PermissionsViewModelTests: XCTestCase {

    // MARK: - Helpers

    private func makeVM(permissions: [Permission]) -> PermissionsViewModel {
        let vm = PermissionsViewModel()
        vm.permissions = permissions
        vm.applyFilter()
        return vm
    }

    private func perm(
        bundleID: String = "com.example.App",
        serviceKey: String = "kTCCServiceCamera",
        serviceName: String = "Camera",
        appName: String = "Example App",
        appPath: String = "/Applications",
        authValue: Int = 2,
        source: String = "User",
        clientType: Int = 0
    ) -> Permission {
        Permission(
            serviceKey:   serviceKey,
            serviceName:  serviceName,
            serviceIcon:  "📷",
            bundleID:     bundleID,
            appName:      appName,
            appPath:      appPath,
            authValue:    authValue,
            authReason:   4,
            lastModified: 1_700_000_000,
            source:       source,
            clientType:   clientType
        )
    }

    // MARK: - Initial state

    func testInitialFilteredPermissionsMatchesAll() {
        let perms = [perm(), perm(bundleID: "com.other.App", appName: "Other App")]
        let vm = makeVM(permissions: perms)
        XCTAssertEqual(vm.filteredPermissions.count, 2)
    }

    func testInitialFiltersAreInactive() {
        let vm = PermissionsViewModel()
        XCTAssertFalse(vm.hasActiveFilters)
        XCTAssertNil(vm.statusFilter)
        XCTAssertNil(vm.serviceFilter)
        XCTAssertNil(vm.appNameFilter)
    }

    // MARK: - Status filter

    func testStatusFilterAllowed() {
        let perms = [
            perm(authValue: 2),   // allowed
            perm(bundleID: "com.b.App", authValue: 0),  // denied
            perm(bundleID: "com.c.App", authValue: 3),  // limited
        ]
        let vm = makeVM(permissions: perms)
        vm.statusFilter = Permission.AuthStatus.allowed
        XCTAssertEqual(vm.filteredPermissions.count, 1)
        XCTAssertEqual(vm.filteredPermissions.first?.authStatus, .allowed)
    }

    func testStatusFilterDenied() {
        let perms = [
            perm(authValue: 2),
            perm(bundleID: "com.b.App", authValue: 0),
        ]
        let vm = makeVM(permissions: perms)
        vm.statusFilter = Permission.AuthStatus.denied
        XCTAssertEqual(vm.filteredPermissions.count, 1)
        XCTAssertEqual(vm.filteredPermissions.first?.authStatus, .denied)
    }

    func testStatusFilterLimited() {
        let perms = [
            perm(authValue: 2),
            perm(bundleID: "com.b.App", authValue: 3),
        ]
        let vm = makeVM(permissions: perms)
        vm.statusFilter = Permission.AuthStatus.limited
        XCTAssertEqual(vm.filteredPermissions.count, 1)
        XCTAssertEqual(vm.filteredPermissions.first?.authStatus, .limited)
    }

    func testStatusFilterNilShowsAll() {
        let perms = [perm(authValue: 2), perm(bundleID: "com.b.App", authValue: 0)]
        let vm = makeVM(permissions: perms)
        vm.statusFilter = Permission.AuthStatus.denied
        vm.statusFilter = nil
        XCTAssertEqual(vm.filteredPermissions.count, 2)
    }

    // MARK: - Service filter

    func testServiceFilterNarrowsResults() {
        let perms = [
            perm(serviceKey: "kTCCServiceCamera",      serviceName: "Camera"),
            perm(bundleID: "com.b.App", serviceKey: "kTCCServiceMicrophone", serviceName: "Microphone"),
        ]
        let vm = makeVM(permissions: perms)
        vm.serviceFilter = "Camera"
        XCTAssertEqual(vm.filteredPermissions.count, 1)
        XCTAssertEqual(vm.filteredPermissions.first?.serviceName, "Camera")
    }

    func testServiceFilterNilShowsAll() {
        let perms = [
            perm(serviceKey: "kTCCServiceCamera",      serviceName: "Camera"),
            perm(bundleID: "com.b.App", serviceKey: "kTCCServiceMicrophone", serviceName: "Microphone"),
        ]
        let vm = makeVM(permissions: perms)
        vm.serviceFilter = "Camera"
        vm.serviceFilter = nil
        XCTAssertEqual(vm.filteredPermissions.count, 2)
    }

    // MARK: - App name filter

    func testAppNameFilterNarrowsResults() {
        let perms = [
            perm(appName: "Safari"),
            perm(bundleID: "com.b.App", appName: "Chrome"),
        ]
        let vm = makeVM(permissions: perms)
        vm.appNameFilter = "Safari"
        XCTAssertEqual(vm.filteredPermissions.count, 1)
        XCTAssertEqual(vm.filteredPermissions.first?.appName, "Safari")
    }

    // MARK: - Text search

    func testTextSearchByAppName() {
        let perms = [
            perm(appName: "Safari"),
            perm(bundleID: "com.b.App", appName: "Chrome"),
        ]
        let vm = makeVM(permissions: perms)
        vm.filterText = "safari"
        XCTAssertEqual(vm.filteredPermissions.count, 1)
        XCTAssertEqual(vm.filteredPermissions.first?.appName, "Safari")
    }

    func testTextSearchByBundleID() {
        let perms = [
            perm(bundleID: "com.apple.Safari"),
            perm(bundleID: "com.google.Chrome"),
        ]
        let vm = makeVM(permissions: perms)
        vm.filterText = "google"
        XCTAssertEqual(vm.filteredPermissions.count, 1)
        XCTAssertEqual(vm.filteredPermissions.first?.bundleID, "com.google.Chrome")
    }

    func testTextSearchByServiceName() {
        let perms = [
            perm(serviceKey: "kTCCServiceCamera",      serviceName: "Camera"),
            perm(bundleID: "com.b.App", serviceKey: "kTCCServiceMicrophone", serviceName: "Microphone"),
        ]
        let vm = makeVM(permissions: perms)
        vm.filterText = "micro"
        XCTAssertEqual(vm.filteredPermissions.count, 1)
        XCTAssertEqual(vm.filteredPermissions.first?.serviceName, "Microphone")
    }

    func testTextSearchByStatusLabel() {
        let perms = [
            perm(authValue: 2),
            perm(bundleID: "com.b.App", authValue: 0),
        ]
        let vm = makeVM(permissions: perms)
        vm.filterText = "denied"
        XCTAssertEqual(vm.filteredPermissions.count, 1)
        XCTAssertEqual(vm.filteredPermissions.first?.authStatus, .denied)
    }

    func testMissingKeywordShowsOrphans() {
        let perms = [
            perm(appPath: "/Applications/Safari.app"),
            perm(bundleID: "com.b.App", appPath: "/Applications/NonExistent_12345.app"),
        ]
        let vm = makeVM(permissions: perms)
        vm.filterText = "missing"
        XCTAssertTrue(vm.filteredPermissions.allSatisfy { !$0.isPathValid })
    }

    func testInvalidKeywordShowsOrphans() {
        let perms = [
            perm(appPath: "/Applications/Safari.app"),
            perm(bundleID: "com.b.App", appPath: "/Applications/NonExistent_12345.app"),
        ]
        let vm = makeVM(permissions: perms)
        vm.filterText = "invalid"
        XCTAssertTrue(vm.filteredPermissions.allSatisfy { !$0.isPathValid })
    }

    func testEmptySearchShowsAll() {
        let perms = [perm(), perm(bundleID: "com.b.App")]
        let vm = makeVM(permissions: perms)
        vm.filterText = "xyz_not_found"
        vm.filterText = ""
        XCTAssertEqual(vm.filteredPermissions.count, 2)
    }

    // MARK: - Combined filters

    func testStatusAndServiceFilterCombined() {
        let perms = [
            perm(serviceKey: "kTCCServiceCamera", serviceName: "Camera", authValue: 2),
            perm(bundleID: "com.b.App", serviceKey: "kTCCServiceCamera", serviceName: "Camera", authValue: 0),
            perm(bundleID: "com.c.App", serviceKey: "kTCCServiceMicrophone", serviceName: "Microphone", authValue: 2),
        ]
        let vm = makeVM(permissions: perms)
        vm.statusFilter = Permission.AuthStatus.allowed
        vm.serviceFilter = "Camera"
        XCTAssertEqual(vm.filteredPermissions.count, 1)
        XCTAssertEqual(vm.filteredPermissions.first?.bundleID, "com.example.App")
    }

    func testStatusFilterAndTextSearchCombined() {
        let perms = [
            perm(appName: "Safari",  authValue: 2),
            perm(bundleID: "com.b.App", appName: "Safari", authValue: 0),
            perm(bundleID: "com.c.App", appName: "Chrome", authValue: 2),
        ]
        let vm = makeVM(permissions: perms)
        vm.statusFilter = Permission.AuthStatus.allowed
        vm.filterText = "safari"
        XCTAssertEqual(vm.filteredPermissions.count, 1)
        XCTAssertEqual(vm.filteredPermissions.first?.appName, "Safari")
        XCTAssertEqual(vm.filteredPermissions.first?.authStatus, .allowed)
    }

    // MARK: - clearFilters

    func testClearFiltersResetsAll() {
        let perms = [perm(), perm(bundleID: "com.b.App")]
        let vm = makeVM(permissions: perms)
        vm.statusFilter = Permission.AuthStatus.denied
        vm.serviceFilter = "Camera"
        vm.appNameFilter = "Safari"
        vm.clearFilters()
        XCTAssertNil(vm.statusFilter)
        XCTAssertNil(vm.serviceFilter)
        XCTAssertNil(vm.appNameFilter)
        XCTAssertFalse(vm.hasActiveFilters)
        XCTAssertEqual(vm.filteredPermissions.count, 2)
    }

    // MARK: - Stats

    func testStatsTotal() {
        let perms = [perm(), perm(bundleID: "com.b.App"), perm(bundleID: "com.c.App")]
        let vm = makeVM(permissions: perms)
        XCTAssertEqual(vm.stats.total, 3)
    }

    func testStatsShowingReflectsFilteredCount() {
        let perms = [perm(authValue: 2), perm(bundleID: "com.b.App", authValue: 0)]
        let vm = makeVM(permissions: perms)
        vm.statusFilter = Permission.AuthStatus.denied
        XCTAssertEqual(vm.stats.showing, 1)
        XCTAssertEqual(vm.stats.total, 2)
    }

    func testStatsAllowedDeniedLimitedCounts() {
        let perms = [
            perm(authValue: 2),
            perm(bundleID: "com.b.App", authValue: 2),
            perm(bundleID: "com.c.App", authValue: 0),
            perm(bundleID: "com.d.App", authValue: 3),
        ]
        let vm = makeVM(permissions: perms)
        XCTAssertEqual(vm.stats.allowed, 2)
        XCTAssertEqual(vm.stats.denied, 1)
        XCTAssertEqual(vm.stats.limited, 1)
    }

    func testStatsMissingPathsCountsAllPermissions() {
        let perms = [
            perm(appPath: "/Applications/Safari.app"),
            perm(bundleID: "com.b.App", appPath: "/NoSuchApp_99999.app"),
        ]
        let vm = makeVM(permissions: perms)
        vm.statusFilter = Permission.AuthStatus.allowed   // narrow filtered list
        XCTAssertEqual(vm.stats.missingPaths, 1)   // counts from full set, not filtered
    }

    // MARK: - uniqueServiceNames / uniqueAppNames

    func testUniqueServiceNamesAreSorted() {
        let perms = [
            perm(serviceKey: "kTCCServiceMicrophone", serviceName: "Microphone"),
            perm(bundleID: "com.b.App", serviceKey: "kTCCServiceCamera", serviceName: "Camera"),
        ]
        let vm = makeVM(permissions: perms)
        let names = vm.uniqueServiceNames
        XCTAssertEqual(names, names.sorted())
        XCTAssertTrue(names.contains("Camera"))
        XCTAssertTrue(names.contains("Microphone"))
    }

    func testUniqueAppNamesNoDuplicates() {
        let perms = [
            perm(bundleID: "com.a.App", appName: "Safari"),
            perm(bundleID: "com.b.App", appName: "Safari"),
            perm(bundleID: "com.c.App", appName: "Chrome"),
        ]
        let vm = makeVM(permissions: perms)
        XCTAssertEqual(vm.uniqueAppNames.filter { $0 == "Safari" }.count, 1)
    }

    // MARK: - orphanedPermissions

    func testOrphanedPermissionsExcludesValidPaths() {
        let perms = [
            perm(appPath: "/Applications/Safari.app"),
            perm(bundleID: "com.b.App", appPath: "/NoSuchApp_99999.app"),
        ]
        let vm = makeVM(permissions: perms)
        XCTAssertEqual(vm.orphanedPermissions.count, 1)
        XCTAssertFalse(vm.orphanedPermissions.first!.isPathValid)
    }

    func testOrphanedPermissionsEmptyWhenAllPathsValid() {
        let perms = [perm(appPath: "/Applications")]
        let vm = makeVM(permissions: perms)
        XCTAssertTrue(vm.orphanedPermissions.isEmpty)
    }

    // MARK: - selectedPermission

    func testSelectedPermissionCanBeSet() {
        let p = perm()
        let vm = makeVM(permissions: [p])
        vm.selectedPermission = p
        XCTAssertEqual(vm.selectedPermission?.bundleID, p.bundleID)
    }

    func testSelectedPermissionDefaultsToNil() {
        let vm = PermissionsViewModel()
        XCTAssertNil(vm.selectedPermission)
    }
}
