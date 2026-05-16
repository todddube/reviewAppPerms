import SwiftUI
import ReviewAppPermsKit

/// Displays the permission list in a sortable, selectable `Table`.
struct PermissionsTableView: View {

    @Binding var permissions: [Permission]
    @Binding var selection: Permission.ID?

    @State private var sortOrder = [KeyPathComparator(\Permission.appName)]

    var body: some View {
        Table(permissions, selection: $selection, sortOrder: $sortOrder) {

            // App Name column — shows ⚠ badge for orphaned entries
            TableColumn("App Name", value: \.appName) { perm in
                HStack(spacing: 4) {
                    Text(perm.appName)
                        .lineLimit(1)
                    if !perm.isPathValid {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.yellow)
                            .font(.caption)
                            .help("App path not found — may be uninstalled")
                    }
                }
            }
            .width(min: 130, ideal: 180)

            // Service column — icon + name
            TableColumn("Service", value: \.serviceName) { perm in
                HStack(spacing: 4) {
                    Text(perm.serviceIcon)
                    Text(perm.serviceName)
                        .lineLimit(1)
                }
            }
            .width(min: 120, ideal: 160)

            // Status column — coloured indicator
            TableColumn("Status") { perm in
                statusLabel(for: perm)
            }
            .width(min: 80, ideal: 90)

            // Bundle ID / path column
            TableColumn("Bundle ID", value: \.bundleID) { perm in
                Text(perm.bundleID)
                    .lineLimit(1)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            .width(min: 160, ideal: 260)

            // Last modified column
            TableColumn("Modified", value: \.modifiedString) { perm in
                Text(perm.modifiedString)
                    .foregroundStyle(.secondary)
                    .font(.callout)
            }
            .width(min: 110, ideal: 130)

            // Source column — "User" in blue, "System" in gray
            TableColumn("Source", value: \.source) { perm in
                Text(perm.source)
                    .foregroundStyle(perm.source == "System" ? Color.secondary : Color.blue)
                    .fontWeight(perm.source == "User" ? .medium : .regular)
            }
            .width(min: 55, ideal: 65)
        }
        .onChange(of: sortOrder) { newOrder in
            permissions.sort(using: newOrder)
        }
    }

    // MARK: - Helpers

    @ViewBuilder
    private func statusLabel(for perm: Permission) -> some View {
        switch perm.authStatus {
        case .allowed:
            Label {
                Text("Allowed").fontWeight(.medium)
            } icon: {
                Image(systemName: "circle.fill").font(.system(size: 8))
            }
            .foregroundStyle(Color.green)
        case .denied:
            Label {
                Text("Denied").fontWeight(.medium)
            } icon: {
                Image(systemName: "xmark").font(.system(size: 9))
            }
            .foregroundStyle(Color.red)
        case .limited:
            Label {
                Text("Limited").fontWeight(.medium)
            } icon: {
                Image(systemName: "circle.lefthalf.filled").font(.system(size: 8))
            }
            .foregroundStyle(Color.yellow)
        case .unknown:
            Text("Unknown")
                .foregroundStyle(.secondary)
        }
    }
}
