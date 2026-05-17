import AppKit

/// Resolves bundle identifiers to application names and paths.
///
/// Uses `NSWorkspace.urlForApplication(withBundleIdentifier:)` which queries LaunchServices
/// directly — no subprocesses, no waiting. Results are cached for the process lifetime.
/// Call `clearCache()` before a forced reload.
public final class AppResolver {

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

        // Fallback: derive display name from the last component of the bundle ID
        let parts = bundleID.split(separator: ".")
        let raw = parts.last.map(String.init) ?? bundleID
        let name = raw
            .replacingOccurrences(of: "-", with: " ")
            .split(separator: " ")
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
            .joined(separator: " ")
        return (name.isEmpty ? bundleID : name, "Path not found")
    }
}
