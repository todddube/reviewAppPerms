import Foundation

/// Represents a single TCC permission entry read from a TCC database.
public struct Permission: Identifiable, Codable, Hashable, Sendable {

    // MARK: - Auth Status

    /// The interpreted authorisation state of a TCC entry.
    public enum AuthStatus: Int, Codable {
        case denied  = 0
        case allowed = 2
        case limited = 3
        case unknown = -1
    }

    // MARK: - Stored Properties

    /// TCC service key, e.g. "kTCCServiceCamera"
    public var serviceKey: String
    /// Human-readable service name, e.g. "Camera"
    public var serviceName: String
    /// Emoji icon for the service, e.g. "📷"
    public var serviceIcon: String
    /// Bundle identifier or absolute path when clientType == 1
    public var bundleID: String
    /// Resolved application display name
    public var appName: String
    /// Resolved application path on disk, or "Path not found"
    public var appPath: String
    /// Raw integer from TCC (0=deny, 1=user-denied, 2=allow, 3=limited)
    public var authValue: Int
    /// auth_reason column from TCC
    public var authReason: Int
    /// Unix timestamp of last modification
    public var lastModified: Int
    /// "User" or "System" — which TCC database this came from
    public var source: String
    /// 0 = bundle ID, 1 = absolute path
    public var clientType: Int
    /// Whether the app exists on disk. Computed **once** at construction (and re-derived by
    /// `PermissionManager` after path resolution) so hot paths — table rows, stats, filters —
    /// read a cached `Bool` instead of hitting the filesystem on every access.
    public var isPathValid: Bool

    // MARK: - Identifiable

    public var id: String { rowKey }

    // MARK: - Computed Properties

    /// Interpreted status enum value (auth_value 1 also means denied)
    public var authStatus: AuthStatus {
        if authValue == 1 { return .denied }
        return AuthStatus(rawValue: authValue) ?? .unknown
    }

    /// Determines whether an application exists on disk for the given fields.
    ///
    /// Kept as a `static` helper (rather than an instance computed property) so the result can be
    /// computed once and stored in `isPathValid`, avoiding repeated `FileManager` calls on the
    /// main thread during rendering, filtering, and stats.
    public static func pathIsValid(clientType: Int, bundleID: String, appPath: String) -> Bool {
        if clientType == 1 {
            // The "bundleID" column is actually a path for clientType == 1
            return FileManager.default.fileExists(atPath: bundleID)
        }
        if appPath.isEmpty || appPath == "Path not found" || appPath == "Unknown" {
            return false
        }
        return FileManager.default.fileExists(atPath: appPath)
    }

    private static let modifiedFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    /// Formatted date string for display (e.g. "2024-01-15 14:30")
    public var modifiedString: String {
        guard lastModified > 0 else { return "—" }
        let date = Date(timeIntervalSince1970: TimeInterval(lastModified))
        return Self.modifiedFormatter.string(from: date)
    }

    /// The tccutil service name for this permission, if supported.
    public var tccutilService: String? {
        ServiceDefinitions.tccutilMap[serviceKey]
    }

    /// The x-apple.systempreferences URL for the relevant privacy pane.
    public var settingsURL: URL? {
        guard let pane = ServiceDefinitions.settingsPaneMap[serviceKey] else { return nil }
        let urlString = "x-apple.systempreferences:com.apple.preference.security?\(pane)"
        return URL(string: urlString)
    }

    /// Human-readable description of the TCC auth_reason value.
    public var authReasonDescription: String {
        switch authReason {
        case 1:  return "Error"
        case 2:  return "User Consent"
        case 3:  return "User Set"
        case 4:  return "System Set"
        case 5:  return "Service Policy"
        case 6:  return "MDM Policy"
        case 7:  return "Override Policy"
        case 8:  return "Missing Usage String"
        case 9:  return "Prompt Timeout"
        case 10: return "Preflight Unknown"
        case 11: return "Entitled"
        case 12: return "App Type Policy"
        default: return "Unknown"
        }
    }

    /// A stable unique key combining source, bundleID, and serviceKey.
    public var rowKey: String {
        "\(source):\(bundleID):\(serviceKey)"
    }

    // MARK: - Initialiser

    public init(
        serviceKey: String,
        serviceName: String,
        serviceIcon: String,
        bundleID: String,
        appName: String,
        appPath: String,
        authValue: Int,
        authReason: Int,
        lastModified: Int,
        source: String,
        clientType: Int
    ) {
        self.serviceKey   = serviceKey
        self.serviceName  = serviceName
        self.serviceIcon  = serviceIcon
        self.bundleID     = bundleID
        self.appName      = appName
        self.appPath      = appPath
        self.authValue    = authValue
        self.authReason   = authReason
        self.lastModified = lastModified
        self.source       = source
        self.clientType   = clientType
        self.isPathValid  = Self.pathIsValid(clientType: clientType, bundleID: bundleID, appPath: appPath)
    }
}
