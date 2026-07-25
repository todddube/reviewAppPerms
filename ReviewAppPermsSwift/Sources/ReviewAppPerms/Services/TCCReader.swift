import Foundation
import SQLite3

/// Errors that can be thrown when reading a TCC database.
public enum TCCReaderError: Error, LocalizedError {
    case permissionDenied(String)
    case databaseLocked(String)
    case noAccessTable
    case other(String)

    public var errorDescription: String? {
        switch self {
        case .permissionDenied(let msg):
            return "Permission denied: \(msg). Grant Full Disk Access to this app in System Settings → Privacy & Security → Full Disk Access."
        case .databaseLocked(let msg):
            return "Database locked or unreadable: \(msg)"
        case .noAccessTable:
            return "TCC database does not contain the expected 'access' table."
        case .other(let msg):
            return msg
        }
    }
}

/// Reads entries from a TCC SQLite database file.
public struct TCCReader {

    /// Reads all permission entries from the given TCC database URL.
    ///
    /// The database is first copied to a temporary file to avoid locking the live DB.
    ///
    /// - Parameters:
    ///   - dbURL: URL of the TCC.db file to read.
    ///   - source: Label to attach to each permission ("User" or "System").
    /// - Returns: Array of `Permission` values parsed from the database.
    /// - Throws: `TCCReaderError` on access or parsing failures.
    public static func read(dbURL: URL, source: String) throws -> [Permission] {
        let fm = FileManager.default

        // Verify source file exists before attempting copy
        guard fm.fileExists(atPath: dbURL.path) else {
            return []
        }

        // Copy into a dedicated, owner-only temp directory so we don't lock the live TCC
        // database. A private subdirectory (not a bare temp file) lets us keep the WAL/SHM
        // sidecars alongside the main DB and purge the whole set on exit — the copies contain
        // every app's privacy decisions, so we minimise their on-disk footprint and readability.
        let tmpDir = fm.temporaryDirectory
            .appendingPathComponent("reviewAppPerms-\(UUID().uuidString)", isDirectory: true)
        let tmpDB = tmpDir.appendingPathComponent("TCC.db")

        defer {
            try? fm.removeItem(at: tmpDir)
        }

        do {
            try fm.createDirectory(
                at: tmpDir,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700]
            )
            try fm.copyItem(at: dbURL, to: tmpDB)
            try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: tmpDB.path)

            // TCC databases run in WAL journaling mode: recently written rows may live in the
            // `-wal` sidecar until checkpointed. Copy `-wal`/`-shm` when present so a read of
            // the snapshot reflects the latest changes rather than a stale main-file view.
            for suffix in ["-wal", "-shm"] {
                let sidecar = URL(fileURLWithPath: dbURL.path + suffix)
                guard fm.fileExists(atPath: sidecar.path) else { continue }
                let dst = URL(fileURLWithPath: tmpDB.path + suffix)
                try? fm.copyItem(at: sidecar, to: dst)
                try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: dst.path)
            }
        } catch let error as NSError {
            let isPermissionError =
                (error.domain == NSCocoaErrorDomain && error.code == NSFileReadNoPermissionError)
                || (error.domain == NSPOSIXErrorDomain && error.code == 1) // EPERM
                || error.localizedDescription.contains("Operation not permitted")
                || error.localizedDescription.contains("permission")
            if isPermissionError {
                throw TCCReaderError.permissionDenied(dbURL.path)
            }
            throw TCCReaderError.other("Failed to copy database: \(error.localizedDescription)")
        }

        return try readFromTemp(tmpURL: tmpDB, source: source)
    }

    // MARK: - Private

    private static func readFromTemp(tmpURL: URL, source: String) throws -> [Permission] {
        var db: OpaquePointer?
        // Open the *private copy* read-write (not the live DB) so SQLite can integrate/checkpoint
        // the copied `-wal` frames; a read-only open would silently ignore uncheckpointed rows.
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_NOMUTEX

        let openResult = sqlite3_open_v2(tmpURL.path, &db, flags, nil)
        guard openResult == SQLITE_OK, let db = db else {
            let errMsg = db.map { String(cString: sqlite3_errmsg($0)) } ?? "unknown error"
            sqlite3_close(db)
            if errMsg.lowercased().contains("locked") {
                throw TCCReaderError.databaseLocked(errMsg)
            }
            throw TCCReaderError.other("Cannot open database: \(errMsg)")
        }
        defer { sqlite3_close(db) }

        // Verify the 'access' table exists
        guard tableExists(db: db, tableName: "access") else {
            throw TCCReaderError.noAccessTable
        }

        return try queryPermissions(db: db, source: source)
    }

    private static func tableExists(db: OpaquePointer, tableName: String) -> Bool {
        let sql = "SELECT name FROM sqlite_master WHERE type='table' AND name='\(tableName)'"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return false }
        defer { sqlite3_finalize(stmt) }
        return sqlite3_step(stmt) == SQLITE_ROW
    }

    private static func queryPermissions(db: OpaquePointer, source: String) throws -> [Permission] {
        let sql = """
            SELECT
                service,
                client,
                COALESCE(client_type, 0) AS client_type,
                COALESCE(auth_value, 0)  AS auth_value,
                COALESCE(auth_reason, 0) AS auth_reason,
                COALESCE(last_modified, 0) AS last_modified
            FROM access
            """

        var stmt: OpaquePointer?
        let prepResult = sqlite3_prepare_v2(db, sql, -1, &stmt, nil)
        guard prepResult == SQLITE_OK else {
            let errMsg = String(cString: sqlite3_errmsg(db))
            throw TCCReaderError.other("Cannot prepare query: \(errMsg)")
        }
        defer { sqlite3_finalize(stmt) }

        var permissions: [Permission] = []

        while sqlite3_step(stmt) == SQLITE_ROW {
            // Safe nil-handling for all text columns
            let serviceKey  = sqlite3_column_text(stmt, 0).map { String(cString: $0) } ?? ""
            let bundleID    = sqlite3_column_text(stmt, 1).map { String(cString: $0) } ?? ""
            let clientType  = Int(sqlite3_column_int(stmt, 2))
            let authValue   = Int(sqlite3_column_int(stmt, 3))
            let authReason  = Int(sqlite3_column_int(stmt, 4))
            let lastModified = Int(sqlite3_column_int(stmt, 5))

            guard !serviceKey.isEmpty, !bundleID.isEmpty else { continue }

            let (serviceName, serviceIcon) = ServiceDefinitions.serviceMap[serviceKey]
                ?? (serviceKey.replacingOccurrences(of: "kTCCService", with: ""), "lock.fill")

            // App resolution is deferred — will be resolved by AppResolver later
            let permission = Permission(
                serviceKey:   serviceKey,
                serviceName:  serviceName,
                serviceIcon:  serviceIcon,
                bundleID:     bundleID,
                appName:      "",          // resolved later by PermissionManager
                appPath:      "",          // resolved later by PermissionManager
                authValue:    authValue,
                authReason:   authReason,
                lastModified: lastModified,
                source:       source,
                clientType:   clientType
            )
            permissions.append(permission)
        }

        return permissions
    }
}
