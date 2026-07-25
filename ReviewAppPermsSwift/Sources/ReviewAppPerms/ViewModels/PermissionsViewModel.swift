import Foundation
import Observation

/// Statistics derived from the current filtered set of permissions.
public struct PermissionStats {
    public var total: Int
    public var showing: Int
    public var allowed: Int
    public var denied: Int
    public var limited: Int
    public var missingPaths: Int

    public init(total: Int = 0, showing: Int = 0, allowed: Int = 0,
                denied: Int = 0, limited: Int = 0, missingPaths: Int = 0) {
        self.total = total
        self.showing = showing
        self.allowed = allowed
        self.denied = denied
        self.limited = limited
        self.missingPaths = missingPaths
    }
}

/// Main view model powering the permission manager UI.
@MainActor
@Observable
public final class PermissionsViewModel {

    // MARK: - Observable state

    /// The full, unfiltered list of permissions (after deduplication and sorting).
    public var permissions: [Permission] = []
    /// The subset of permissions matching the current filter text.
    public var filteredPermissions: [Permission] = []
    /// The text typed into the search / filter field.
    public var filterText: String = "" {
        didSet { applyFilter() }
    }
    /// Non-fatal error messages from the last fetch (e.g. FDA warnings).
    public var errors: [String] = []
    /// True while a fetch or reload is in progress.
    public var isLoading: Bool = false
    /// True when the current data was served from the disk cache.
    public var fromCache: Bool = false
    /// When the current data was fetched.
    public var fetchedAt: Date? = nil
    /// The permission row currently selected / highlighted in the table.
    public var selectedPermission: Permission? = nil

    /// The active sort order, kept in the view model so it persists across filter changes.
    /// Sorting lives here (the single owner) so column-header clicks and filter changes share
    /// one code path — see `applyFilter()`.
    public var sortOrder: [KeyPathComparator<Permission>] = [.init(\Permission.appName)] {
        didSet { applyFilter() }
    }

    // MARK: - Categorical filters

    /// Filter by permission status (nil = show all).
    public var statusFilter: Permission.AuthStatus? = nil {
        didSet { applyFilter() }
    }
    /// Filter by service name (nil = show all).
    public var serviceFilter: String? = nil {
        didSet { applyFilter() }
    }
    /// Filter by app name (nil = show all).
    public var appNameFilter: String? = nil {
        didSet { applyFilter() }
    }

    // MARK: - Computed

    /// Statistical summary of the current view.
    ///
    /// Cached and recomputed only inside `applyFilter()` (not on every SwiftUI body evaluation),
    /// since `statsBar` reads it on each render.
    public private(set) var stats = PermissionStats()

    /// Recomputes `stats` from the current `permissions` / `filteredPermissions`.
    private func recomputeStats() {
        var allowed = 0, denied = 0, limited = 0
        for p in filteredPermissions {
            switch p.authStatus {
            case .allowed: allowed += 1
            case .denied:  denied  += 1
            case .limited: limited += 1
            case .unknown: break
            }
        }
        stats = PermissionStats(
            total:        permissions.count,
            showing:      filteredPermissions.count,
            allowed:      allowed,
            denied:       denied,
            limited:      limited,
            missingPaths: permissions.filter { !$0.isPathValid }.count
        )
    }

    /// All permissions whose application path is no longer valid on disk.
    public var orphanedPermissions: [Permission] {
        permissions.filter { !$0.isPathValid }
    }

    /// Sorted list of unique service names across all permissions.
    public var uniqueServiceNames: [String] {
        Array(Set(permissions.map(\.serviceName))).sorted()
    }

    /// Sorted list of unique app names across all permissions.
    public var uniqueAppNames: [String] {
        Array(Set(permissions.map(\.appName))).sorted()
    }

    /// True when any categorical filter is active.
    public var hasActiveFilters: Bool {
        statusFilter != nil || serviceFilter != nil || appNameFilter != nil
    }

    // MARK: - Init

    public init() {}

    // MARK: - Load

    /// Loads permissions, using the cache when available (unless `force` is true).
    ///
    /// - Parameter force: Pass `true` to bypass the cache and re-read TCC databases.
    public func loadPermissions(force: Bool = false) async {
        isLoading = true
        defer { isLoading = false }

        let result = await PermissionManager.shared.loadPermissions(force: force)
        permissions  = result.permissions
        errors       = result.errors
        fetchedAt    = result.fetchedAt
        fromCache    = result.fromCache
        applyFilter()
    }

    /// Clears the app resolver cache and forces a full reload from TCC databases.
    public func reload() async {
        AppResolver.shared.clearCache()
        PermissionCache.shared.invalidate()
        await loadPermissions(force: true)
    }

    /// Resets all categorical filters to their default (show all) state.
    public func clearFilters() {
        statusFilter = nil
        serviceFilter = nil
        appNameFilter = nil
    }

    // MARK: - Filter

    /// Updates `filteredPermissions` by combining categorical filters with the text search.
    ///
    /// Categorical filters (status, service, app name) are applied first, then the text
    /// search narrows within those results. Special text keywords:
    /// - "missing" / "invalid" / "not found" — show only orphaned entries
    public func applyFilter() {
        var result = permissions

        if let status = statusFilter {
            result = result.filter { $0.authStatus == status }
        }
        if let service = serviceFilter {
            result = result.filter { $0.serviceName == service }
        }
        if let app = appNameFilter {
            result = result.filter { $0.appName == app }
        }

        let query = filterText.trimmingCharacters(in: .whitespaces).lowercased()
        if !query.isEmpty {
            let showInvalidOnly = query == "missing" || query == "invalid" || query == "not found"
            result = result.filter { perm in
                if showInvalidOnly {
                    return !perm.isPathValid
                }
                let statusLabel: String
                switch perm.authStatus {
                case .allowed: statusLabel = "allowed"
                case .denied:  statusLabel = "denied"
                case .limited: statusLabel = "limited"
                case .unknown: statusLabel = "unknown"
                }
                return perm.appName.lowercased().contains(query)
                    || perm.serviceName.lowercased().contains(query)
                    || perm.bundleID.lowercased().contains(query)
                    || perm.appPath.lowercased().contains(query)
                    || statusLabel.contains(query)
            }
        }

        result.sort(using: sortOrder)
        filteredPermissions = result
        recomputeStats()
    }
}
