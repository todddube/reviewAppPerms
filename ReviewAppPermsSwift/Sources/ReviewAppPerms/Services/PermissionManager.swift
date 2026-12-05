import Foundation
import AppKit

/// Errors thrown by permission management actions.
public enum PermissionActionError: Error, LocalizedError {
    case unsupportedService(String)
    case appNotInstalled(appName: String, serviceName: String)
    case tccutilFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedService(let service):
            return "'\(service)' cannot be managed via tccutil."
        case .appNotInstalled(let appName, let serviceName):
            // macOS `tccutil reset <service> <bundleID>` resolves the bundle ID through
            // LaunchServices first and fails with OSStatus -10814 when no installed app
            // matches — i.e. this is an orphaned grant for a deleted app. There is no
            // per-app way to clear it; the row is inert until the app is reinstalled.
            return "\(appName) is no longer installed, so macOS can't revoke just its "
                + "\(serviceName) permission. Reinstall the app to revoke it, or reset the "
                + "entire \(serviceName) category in System Settings. (This grant is inert "
                + "while the app is uninstalled.)"
        case .tccutilFailed(let output):
            return "tccutil failed: \(output)"
        }
    }
}

/// Coordinates loading, deduplication, caching, and mutation of TCC permissions.
///
/// All stored properties are immutable `let`s, so this is genuinely `Sendable` — no
/// `@unchecked` escape hatch needed.
public final class PermissionManager: Sendable {

    // MARK: - Singleton

    public static let shared = PermissionManager()

    // MARK: - Database paths

    private let userDBURL: URL = {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/com.apple.TCC/TCC.db")
    }()

    private let systemDBURL = URL(fileURLWithPath: "/Library/Application Support/com.apple.TCC/TCC.db")

    // MARK: - Init

    private init() {}

    // MARK: - Loading

    /// Loads all permissions, returning from cache when available and not forced.
    ///
    /// - Parameter force: When `true`, bypasses the cache and reads TCC databases directly.
    /// - Returns: Tuple of permissions, error strings, fetch timestamp, and whether data came from cache.
    public func loadPermissions(force: Bool = false) async -> (
        permissions: [Permission],
        errors: [String],
        fetchedAt: Date,
        fromCache: Bool
    ) {
        // Attempt cache hit first
        if !force, let cached = PermissionCache.shared.load(), cached.isFresh {
            return (cached.permissions, cached.errors, cached.fetchedAt, true)
        }

        // Run DB reads and app resolution on a background thread so the main actor stays free
        return await Task.detached(priority: .userInitiated) {
            self._loadFromDatabases()
        }.value
    }

    private func _loadFromDatabases() -> (
        permissions: [Permission],
        errors: [String],
        fetchedAt: Date,
        fromCache: Bool
    ) {
        var allPermissions: [Permission] = []
        var errors: [String] = []

        let sources: [(URL, String)] = [(userDBURL, "User"), (systemDBURL, "System")]
        for (url, label) in sources {
            do {
                var rawPerms = try TCCReader.read(dbURL: url, source: label)
                // Resolve app names for each raw permission
                rawPerms = rawPerms.map { perm in
                    var p = perm
                    let resolved = AppResolver.shared.resolve(bundleID: perm.bundleID, clientType: perm.clientType)
                    p.appName = resolved.name
                    p.appPath = resolved.path
                    // Path was empty when TCCReader built this row; re-derive validity now that
                    // the real app path is known (single filesystem check, off the main thread).
                    p.isPathValid = Permission.pathIsValid(
                        clientType: p.clientType, bundleID: p.bundleID, appPath: p.appPath
                    )
                    return p
                }
                allPermissions.append(contentsOf: rawPerms)
            } catch TCCReaderError.permissionDenied(let msg) {
                errors.append("Cannot read \(label) TCC database — \(msg)")
            } catch TCCReaderError.databaseLocked(let msg) {
                errors.append("\(label) DB locked or unreadable: \(msg)")
            } catch TCCReaderError.noAccessTable {
                // Skip silently — the DB exists but has no access table
            } catch {
                errors.append("\(label) DB error: \(error.localizedDescription)")
            }
        }

        // Deduplicate *across* the user and system databases, keeping the most recently
        // modified entry. The key deliberately excludes `source` (unlike `rowKey`) so that a
        // User-DB and System-DB record for the same app+service collapse into one — otherwise
        // the same permission would appear twice. `clientType` is included because a bundle-ID
        // and a path row can share a string but mean different things.
        var seen: [String: Permission] = [:]
        for perm in allPermissions {
            let dedupKey = "\(perm.clientType):\(perm.bundleID):\(perm.serviceKey)"
            let existing = seen[dedupKey]
            if existing == nil || perm.lastModified > existing!.lastModified {
                seen[dedupKey] = perm
            }
        }

        // Sort by app name (case-insensitive) then service name
        let sorted = seen.values.sorted {
            let nameCompare = $0.appName.lowercased().compare($1.appName.lowercased())
            if nameCompare != .orderedSame { return nameCompare == .orderedAscending }
            return $0.serviceName < $1.serviceName
        }

        let fetchedAt = Date()
        PermissionCache.shared.save(permissions: sorted, errors: errors, fetchedAt: fetchedAt)

        return (sorted, errors, fetchedAt, false)
    }

    // MARK: - Revoke

    /// Revokes a single permission via `tccutil reset <service> <bundleID>`.
    ///
    /// - Parameter permission: The permission entry to revoke.
    /// - Throws: `PermissionActionError` if the service is not supported or tccutil fails.
    public func revokePermission(_ permission: Permission) async throws {
        guard let service = permission.tccutilService else {
            throw PermissionActionError.unsupportedService(permission.serviceName)
        }
        // clientType == 1 means the "bundleID" field is actually a file path — tccutil requires
        // a real bundle identifier and will silently do nothing when given a path.
        guard permission.clientType != 1 else {
            throw PermissionActionError.unsupportedService(permission.serviceName)
        }
        do {
            try await Task.detached(priority: .userInitiated) { [self] in
                _ = try self.runTccutil(args: ["reset", service, permission.bundleID])
            }.value
        } catch let error as PermissionActionError {
            // Re-map the "app not installed" failure into an actionable message rather than
            // surfacing the raw `tccutil: No such bundle identifier … (-10814)` string.
            if case .tccutilFailed(let output) = error, Self.isAppNotInstalledFailure(output) {
                throw PermissionActionError.appNotInstalled(
                    appName: permission.appName.isEmpty ? permission.bundleID : permission.appName,
                    serviceName: permission.serviceName
                )
            }
            throw error
        }
    }

    /// Whether a `tccutil` failure indicates the target bundle ID has no installed app.
    ///
    /// `tccutil reset` resolves the bundle ID via LaunchServices and returns OSStatus
    /// -10814 (`kLSApplicationNotFoundErr`) when nothing matches — the signature of an
    /// orphaned grant left behind by a deleted app.
    private static func isAppNotInstalledFailure(_ output: String) -> Bool {
        output.contains("-10814")
            || output.localizedCaseInsensitiveContains("No such bundle identifier")
    }

    /// Attempts to revoke all orphaned permissions (those whose app paths no longer exist).
    ///
    /// - Parameter permissions: The full list to scan for orphans.
    /// - Returns: Count of succeeded revocations and a list of failed app names.
    public func revokeAllOrphaned(_ permissions: [Permission]) async -> (succeeded: Int, failed: [String]) {
        // Exclude clientType==1 entries: their "bundleID" is a path, not a bundle ID,
        // and tccutil cannot address them.
        let orphans = permissions.filter { !$0.isPathValid && $0.tccutilService != nil && $0.clientType != 1 }
        var succeeded = 0
        var failed: [String] = []

        for perm in orphans {
            do {
                try await revokePermission(perm)
                succeeded += 1
            } catch {
                failed.append(perm.appName.isEmpty ? perm.bundleID : perm.appName)
            }
        }

        return (succeeded, failed)
    }

    // MARK: - System Settings

    /// Opens System Settings to the privacy pane relevant to the given permission.
    ///
    /// Falls back to the generic Privacy & Security pane if no specific pane is known.
    ///
    /// - Parameter permission: The permission whose service should be opened.
    public func openSystemSettings(for permission: Permission) {
        let url = permission.settingsURL
            ?? URL(string: "x-apple.systempreferences:com.apple.preference.security")!
        NSWorkspace.shared.open(url)
    }

    // MARK: - Private helpers

    @discardableResult
    private func runTccutil(args: [String]) throws -> String {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        task.arguments = args

        let outPipe = Pipe()
        let errPipe = Pipe()
        task.standardOutput = outPipe
        task.standardError = errPipe

        try task.run()
        task.waitUntilExit()

        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        let output = (String(data: outData, encoding: .utf8) ?? "")
            + (String(data: errData, encoding: .utf8) ?? "")

        if task.terminationStatus != 0 {
            throw PermissionActionError.tccutilFailed(output.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        return output
    }
}
