import Foundation

extension Notification.Name {
    /// Posted by StartupView when Full Disk Access transitions from denied → granted.
    static let fullDiskAccessGranted = Notification.Name("ReviewAppPerms.fullDiskAccessGranted")
}

/// Static metadata for the app, referenced by the startup screen and About panel.
enum AppInfo {
    static let name            = "ReviewAppPerms"
    static let version         = "1.0.0"
    static let build           = "1"
    static let author          = "Todd Dube"
    static let bundleIdentifier = "com.todddube.ReviewAppPerms"
    static let description     = "Inspect, audit, and manage macOS TCC privacy permissions for every installed application."
}
