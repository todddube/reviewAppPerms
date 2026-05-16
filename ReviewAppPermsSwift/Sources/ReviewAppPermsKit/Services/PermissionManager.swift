import Foundation
import AppKit

/// Errors thrown by permission management actions.
public enum PermissionActionError: Error, LocalizedError {
    case unsupportedService(String)
    case tccutilFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedService(let service):
            return "'\(service)' cannot be managed via tccutil."
        case .tccutilFailed(let output):
            return "tccutil failed: \(output)"
        }
    }
}

/// Coordinates loading, deduplication, caching, and mutation of TCC permissions.
public final class PermissionManager {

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

        // Deduplicate by rowKey, keeping the most recently modified entry
        var seen: [String: Permission] = [:]
        for perm in allPermissions {
            let existing = seen[perm.rowKey]
            if existing == nil || perm.lastModified > existing!.lastModified {
                seen[perm.rowKey] = perm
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
    public func revokePermission(_ permission: Permission) throws {
        guard let service = permission.tccutilService else {
            throw PermissionActionError.unsupportedService(permission.serviceName)
        }
        let output = try runTccutil(args: ["reset", service, permission.bundleID])
        if !output.isEmpty {
            // tccutil prints nothing on success; non-empty may indicate an error
            // We don't treat non-empty as failure since some versions print informational output
        }
    }

    /// Attempts to revoke all orphaned permissions (those whose app paths no longer exist).
    ///
    /// - Parameter permissions: The full list to scan for orphans.
    /// - Returns: Count of succeeded revocations and a list of failed app names.
    public func revokeAllOrphaned(_ permissions: [Permission]) -> (succeeded: Int, failed: [String]) {
        let orphans = permissions.filter { !$0.isPathValid && $0.tccutilService != nil }
        var succeeded = 0
        var failed: [String] = []

        for perm in orphans {
            do {
                try revokePermission(perm)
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
