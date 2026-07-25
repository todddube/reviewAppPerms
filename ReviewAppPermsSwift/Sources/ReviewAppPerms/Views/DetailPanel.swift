import SwiftUI

/// Expandable detail panel shown below the table when a permission row is selected.
struct DetailPanel: View {

    let permission: Permission

    /// Called when the user clicks the "Revoke" button.
    var onRevoke: ((Permission) -> Void)?

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerBar
            Divider()
            ScrollView(.vertical) {
                fieldsGrid
                    .padding(14)
                if let cmd = tccutilCommand {
                    tccutilBlock(cmd)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 14)
                }
            }
        }
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.6))
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: 8) {
            Image(systemName: permission.serviceIcon)
                .font(.title3)
                .foregroundStyle(.secondary)
            Text(permission.appName)
                .fontWeight(.semibold)
            Image(systemName: "arrow.right")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(permission.serviceName)
                .foregroundStyle(.secondary)
            Spacer()
            actionButtons
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    // MARK: - Two-column field grid

    private var fieldsGrid: some View {
        // Two equal columns side-by-side
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 6) {
                statusRow
                fieldRow("App",       text: permission.appName)
                fieldRow("Bundle ID", mono: permission.bundleID)
                pathRow
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                fieldRow("Service",  text: "\(permission.serviceName) (\(permission.serviceKey))")
                fieldRow("Modified", text: permission.modifiedString)
                fieldRow("Reason",   text: permission.authReasonDescription)
                fieldRow("Source",   text: "\(permission.source) TCC Database",
                         color: permission.source == "System" ? .secondary : .blue)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Status row (badge style)

    private var statusRow: some View {
        HStack(spacing: 4) {
            label("Status")
            statusBadge
        }
    }

    private var statusBadge: some View {
        let (text, icon, color): (String, String, Color) = {
            switch permission.authStatus {
            case .allowed: return ("Allowed", "checkmark.circle.fill", .green)
            case .denied:  return ("Denied",  "xmark.circle.fill",     .red)
            case .limited: return ("Limited", "minus.circle.fill",     .yellow)
            case .unknown: return ("Unknown (\(permission.authValue))",
                                   "questionmark.circle", .secondary)
            }
        }()
        return Label(text, systemImage: icon)
            .font(.callout.weight(.semibold))
            .foregroundStyle(color)
    }

    // MARK: - Path row (shows warning when missing)

    private var pathRow: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                label("Path")
                if permission.isPathValid {
                    Text(permission.appPath)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                } else {
                    Text(permission.appPath.isEmpty ? "Path not found" : permission.appPath)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.red)
                        .lineLimit(2)
                }
            }
            if !permission.isPathValid {
                Label("App may be uninstalled or moved", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .padding(.leading, 56)
            }
        }
    }

    // MARK: - tccutil command block

    private var tccutilCommand: String? {
        guard let svc = permission.tccutilService else { return nil }
        return "tccutil reset \(svc) \(permission.bundleID)"
    }

    private func tccutilBlock(_ cmd: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: "terminal")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("tccutil command")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(cmd)
                .font(.system(.callout, design: .monospaced))
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                )
        }
    }

    // MARK: - Action buttons

    private var actionButtons: some View {
        HStack(spacing: 6) {
            if permission.tccutilService != nil && permission.clientType != 1 {
                Button {
                    onRevoke?(permission)
                } label: {
                    Label("Revoke", systemImage: "minus.circle")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .tint(.red)
            }

            if permission.isPathValid {
                Button {
                    NSWorkspace.shared.selectFile(permission.appPath, inFileViewerRootedAtPath: "")
                } label: {
                    Label("Reveal", systemImage: "folder")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
            }

            if permission.settingsURL != nil {
                Button {
                    PermissionManager.shared.openSystemSettings(for: permission)
                } label: {
                    Label("System Settings", systemImage: "gearshape")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    // MARK: - Helpers

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(width: 56, alignment: .leading)
    }

    private func fieldRow(_ labelText: String, text: String, color: Color = .primary) -> some View {
        HStack(alignment: .top, spacing: 4) {
            label(labelText)
            Text(text)
                .font(.callout)
                .foregroundStyle(color)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func fieldRow(_ labelText: String, mono text: String) -> some View {
        HStack(alignment: .top, spacing: 4) {
            label(labelText)
            Text(text)
                .font(.system(.callout, design: .monospaced))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
