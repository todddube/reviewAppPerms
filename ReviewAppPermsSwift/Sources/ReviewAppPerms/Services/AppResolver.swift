import AppKit

/// Resolves bundle identifiers to application names and paths.
///
/// Uses `NSWorkspace.urlForApplication(withBundleIdentifier:)` which queries LaunchServices
/// directly — no subprocesses, no waiting. Results are cached for the process lifetime.
/// Call `clearCache()` before a forced reload.
///
/// `@unchecked Sendable` is sound here because the only mutable state (`cache`) is accessed
/// exclusively through `queue`: reads use `queue.sync`, writes use `queue.async(flags: .barrier)`.
/// That concurrent-queue-with-barrier pattern serialises writes against all reads, which the
/// compiler cannot verify on its own — hence `@unchecked` rather than plain `Sendable`.
public final class AppResolver: @unchecked Sendable {

    public static let shared = AppResolver()

    private var cache: [String: (name: String, path: String)] = [:]
    private let queue = DispatchQueue(label: "com.reviewAppPerms.AppResolver", attributes: .concurrent)

    private init() {}

    /// Resolves a bundle ID (or absolute path when `clientType == 1`) to `(name, path)`.
    public func resolve(bundleID: String, clientType: Int) -> (name: String, path: String) {
        let key = "\(clientType):\(bundleID)"

        if let cached = queue.sync(execute: { cache[key] }) {
            return cached
        }

        let result = performResolution(bundleID: bundleID, clientType: clientType)
        queue.async(flags: .barrier) { [weak self] in self?.cache[key] = result }
        return result
    }

    public func clearCache() {
        queue.async(flags: .barrier) { [weak self] in self?.cache.removeAll() }
    }

    /// Derives a human-readable display name from a bundle identifier.
    ///
    /// Used as a fallback when LaunchServices cannot resolve the bundle ID to an installed app.
    /// Takes the last dot-separated component, replaces hyphens with spaces, and title-cases it.
    public static func displayName(fromBundleID bundleID: String) -> String {
        let parts = bundleID.split(separator: ".")
        let raw = parts.last.map(String.init) ?? bundleID
        let name = raw
            .replacingOccurrences(of: "-", with: " ")
            .split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
            .joined(separator: " ")
        return name.isEmpty ? bundleID : name
    }

    // MARK: - Private

    private func performResolution(bundleID: String, clientType: Int) -> (name: String, path: String) {
        if clientType == 1 {
            let url = URL(fileURLWithPath: bundleID)
            return (url.deletingPathExtension().lastPathComponent, bundleID)
        }

        // LaunchServices lookup — fast, synchronous, no subprocess needed
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            let name = url.deletingPathExtension().lastPathComponent
            return (name, url.path)
        }

        return (Self.displayName(fromBundleID: bundleID), "Path not found")
    }
}
