import Foundation

/// Persists fetched permissions to disk so repeated launches avoid hammering TCC databases.
///
/// Cache file: `~/Library/Caches/reviewAppPerms/permissions_cache.json`
/// TTL: 5 minutes (300 seconds)
public final class PermissionCache: Sendable {

    // MARK: - Constants

    /// No mutable stored state (all state lives on disk), so the singleton is genuinely
    /// `Sendable` — no `nonisolated(unsafe)` needed.
    public static let shared = PermissionCache()

    private static let cacheTTL: TimeInterval = 300 // 5 minutes

    private var cacheURL: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        return caches
            .appendingPathComponent("reviewAppPerms", isDirectory: true)
            .appendingPathComponent("permissions_cache.json")
    }

    // MARK: - Codable envelope

    private struct CacheEnvelope: Codable {
        var fetchedAt: Double
        var errors: [String]
        var permissions: [Permission]
    }

    // MARK: - Init

    private init() {}

    // MARK: - Public API

    /// Persists the given permissions and metadata to the cache file.
    ///
    /// - Parameters:
    ///   - permissions: The full list of resolved permissions to cache.
    ///   - errors: Any non-fatal error messages that occurred during fetch.
    ///   - fetchedAt: The timestamp when the data was fetched.
    public func save(permissions: [Permission], errors: [String], fetchedAt: Date) {
        let envelope = CacheEnvelope(
            fetchedAt: fetchedAt.timeIntervalSince1970,
            errors: errors,
            permissions: permissions
        )

        do {
            let dir = cacheURL.deletingLastPathComponent()
            // The cache is a plaintext catalogue of the user's privacy configuration, so keep it
            // owner-only (0700 dir / 0600 file) rather than world-readable defaults.
            try FileManager.default.createDirectory(
                at: dir,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700]
            )
            let data = try JSONEncoder().encode(envelope)
            try data.write(to: cacheURL, options: .atomic)
            try? FileManager.default.setAttributes(
                [.posixPermissions: 0o600], ofItemAtPath: cacheURL.path
            )
        } catch {
            // Non-fatal — just skip caching, but leave a breadcrumb.
            AppLog.cache.error("Failed to write permissions cache: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Loads previously cached permissions.
    ///
    /// - Returns: A tuple containing permissions, errors, the original fetch timestamp,
    ///   and a flag indicating whether the cache is still within the TTL window.
    ///   Returns `nil` if no cache file is present or it cannot be decoded.
    public func load() -> (permissions: [Permission], errors: [String], fetchedAt: Date, isFresh: Bool)? {
        guard FileManager.default.fileExists(atPath: cacheURL.path) else { return nil }

        do {
            let data = try Data(contentsOf: cacheURL)
            let envelope = try JSONDecoder().decode(CacheEnvelope.self, from: data)
            let fetchedAt = Date(timeIntervalSince1970: envelope.fetchedAt)
            let isFresh = Date().timeIntervalSince(fetchedAt) < Self.cacheTTL
            return (envelope.permissions, envelope.errors, fetchedAt, isFresh)
        } catch {
            AppLog.cache.error("Failed to read permissions cache: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    /// Deletes the cache file from disk.
    public func invalidate() {
        try? FileManager.default.removeItem(at: cacheURL)
    }
}
