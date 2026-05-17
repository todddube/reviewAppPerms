import Foundation

public extension Notification.Name {
    /// Posted by StartupView when Full Disk Access transitions from denied → granted.
    static let fullDiskAccessGranted = Notification.Name("ReviewAppPerms.fullDiskAccessGranted")
}

/// Static metadata for the app, referenced by the startup screen and About panel.
public enum AppInfo {
    public static let name            = "ReviewAppPerms"
    public static let version         = "1.0.0"
    public static let build           = "1"
    public static let author          = "Todd Dube"
    public static let bundleIdentifier = "com.todddube.ReviewAppPerms"
    public static let description     = "Inspect, audit, and manage macOS TCC privacy permissions for every installed application."
}
