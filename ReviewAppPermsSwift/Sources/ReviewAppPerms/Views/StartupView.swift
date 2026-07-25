import SwiftUI
import AppKit

/// Shown on every launch (and via Help > About). Displays app identity,
/// purpose, version/author, and the live status of each required system permission.
public struct StartupView: View {

    public init() {}

    @Environment(\.dismiss) private var dismiss
    @State private var hasFullDiskAccess = false

    public var body: some View {
        VStack(spacing: 0) {
            headerSection
            Divider()
            permissionsSection
            Divider()
            footerSection
        }
        .frame(width: 480)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear { refreshPermissions() }
        // Re-check whenever the user returns from System Settings
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshPermissions()
        }
    }

    // MARK: - Sections

    private var headerSection: some View {
        VStack(spacing: 16) {
            appIconView

            Text(AppInfo.name)
                .font(.largeTitle.bold())

            Text(AppInfo.description)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 6) {
                Text("Version \(AppInfo.version)")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text("•")
                    .foregroundStyle(.tertiary)
                Text("By \(AppInfo.author)")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 40)
        .padding(.vertical, 32)
    }

    /// Rounded-rect icon matching the macOS app-icon shape, rendered from an SF Symbol.
    private var appIconView: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(nsColor: .systemBlue), Color(nsColor: .systemIndigo)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 96, height: 96)
                .shadow(color: .black.opacity(0.25), radius: 8, x: 0, y: 4)

            Image(systemName: "shield.checkered")
                .font(.system(size: 50, weight: .medium))
                .foregroundStyle(.white)
        }
    }

    private var permissionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Required Permissions", systemImage: "lock.shield")
                .font(.headline)

            PermissionStatusButton(
                name: "Full Disk Access",
                detail: "Needed to read the TCC privacy databases",
                icon: "internaldrive",
                isGranted: hasFullDiskAccess,
                action: openFDASettings
            )

            Text("Full Disk Access lets this app read the system TCC databases that store all privacy decisions. Without it, only partial data may be available.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
    }

    private var footerSection: some View {
        HStack(spacing: 8) {
            if !hasFullDiskAccess {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.orange)
                    .font(.callout)
                Text("Grant Full Disk Access for full functionality.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("Continue") {
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.return)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
    }

    // MARK: - Permission checks

    private func refreshPermissions() {
        let wasGranted = hasFullDiskAccess
        hasFullDiskAccess = canReadTCCDatabase()
        if !wasGranted && hasFullDiskAccess {
            NotificationCenter.default.post(name: .fullDiskAccessGranted, object: nil)
        }
    }

    /// Probes whether the running process can open the user TCC database for reading.
    ///
    /// Uses an actual `open()` (via `FileHandle(forReadingFrom:)`) rather than
    /// `FileManager.isReadableFile`, because TCC/Full Disk Access is enforced at open time —
    /// a POSIX permission check alone would not reflect whether FDA has been granted.
    private func canReadTCCDatabase() -> Bool {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/com.apple.TCC/TCC.db")
        guard let handle = try? FileHandle(forReadingFrom: url) else { return false }
        try? handle.close()
        return true
    }

    private func openFDASettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!
        NSWorkspace.shared.open(url)
    }
}

// MARK: - PermissionStatusButton

/// Reusable button that displays a named permission with its current grant status.
/// Tapping always opens the relevant System Settings pane.
struct PermissionStatusButton: View {

    let name: String
    let detail: String
    let icon: String
    let isGranted: Bool
    let action: () -> Void

    private var tintColor: Color { isGranted ? .green : .orange }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(tintColor)
                    .frame(width: 32, alignment: .center)

                VStack(alignment: .leading, spacing: 3) {
                    Text(name)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(isGranted ? "Granted — click to open Settings" : "\(detail) — click to grant")
                        .font(.caption)
                        .foregroundStyle(tintColor)
                }

                Spacer()

                Image(systemName: isGranted ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .foregroundStyle(tintColor)
                    .font(.title3)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(tintColor.opacity(0.08))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(tintColor.opacity(0.25), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
        .help(isGranted ? "Open System Settings → Privacy → Full Disk Access"
                        : "Open System Settings to grant Full Disk Access")
    }
}

// MARK: - Preview

#Preview {
    StartupView()
}
