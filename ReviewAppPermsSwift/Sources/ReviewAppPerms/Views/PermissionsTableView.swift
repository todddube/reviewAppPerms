import SwiftUI

/// Displays the permission list in a sortable, selectable `Table`.
struct PermissionsTableView: View {

    @Binding var permissions: [Permission]
    @Binding var selection: Permission.ID?
    @Binding var sortOrder: [KeyPathComparator<Permission>]

    /// Called when the user chooses "Revoke Permission" from the context menu.
    var onRevoke: ((Permission) -> Void)?

    @State private var popoverPermissionID: Permission.ID? = nil
    @State private var showingPopover = false

    var body: some View {
        Table(permissions, selection: $selection, sortOrder: $sortOrder) {

            // App Name — ⚠ badge when path is missing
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

            // Service — colored SF Symbol + name
            TableColumn("Service", value: \.serviceName) { perm in
                HStack(spacing: 5) {
                    Image(systemName: perm.serviceIcon)
                        .foregroundStyle(serviceIconColor(perm.serviceKey))
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 16, alignment: .center)
                    Text(perm.serviceName)
                        .lineLimit(1)
                }
            }
            .width(min: 130, ideal: 170)

            // Status — animated badge
            TableColumn("Status") { perm in
                AnimatedStatusBadge(status: perm.authStatus)
            }
            .width(min: 85, ideal: 95)

            // Bundle ID — plain text; only the ⓘ icon opens the lookup popover
            TableColumn("Bundle ID", value: \.bundleID) { perm in
                BundleIDCell(
                    bundleID: perm.bundleID,
                    isPopoverShown: popoverPermissionID == perm.id && showingPopover,
                    onIconTap: {
                        if popoverPermissionID == perm.id && showingPopover {
                            showingPopover = false
                        } else {
                            popoverPermissionID = perm.id
                            showingPopover = true
                        }
                    },
                    onDismiss: { showingPopover = false }
                )
            }
            .width(min: 160, ideal: 260)


            // Last modified
            TableColumn("Modified", value: \.modifiedString) { perm in
                Text(perm.modifiedString)
                    .foregroundStyle(.secondary)
                    .font(.callout)
            }
            .width(min: 110, ideal: 130)

            // Source — User in accent, System in secondary
            TableColumn("Source", value: \.source) { perm in
                Text(perm.source)
                    .foregroundStyle(perm.source == "System" ? Color.secondary : Color.accentColor)
                    .fontWeight(perm.source == "User" ? .medium : .regular)
            }
            .width(min: 55, ideal: 65)
        }
        .contextMenu(forSelectionType: Permission.ID.self) { selectedIDs in
            if let id = selectedIDs.first,
               let perm = permissions.first(where: { $0.id == id }) {
                if perm.tccutilService != nil && perm.clientType != 1 {
                    Button {
                        onRevoke?(perm)
                    } label: {
                        Label("Revoke Permission", systemImage: "minus.circle")
                    }
                }

                if perm.isPathValid {
                    Button {
                        NSWorkspace.shared.selectFile(perm.appPath, inFileViewerRootedAtPath: "")
                    } label: {
                        Label("Reveal in Finder", systemImage: "folder")
                    }
                }

                if perm.settingsURL != nil {
                    Button {
                        PermissionManager.shared.openSystemSettings(for: perm)
                    } label: {
                        Label("Open in System Settings", systemImage: "gearshape")
                    }
                }
            }
        } primaryAction: { selectedIDs in
            // Double-click does nothing beyond selecting the row
        }
        // Re-sorting is owned by the view model: `sortOrder` binds to `viewModel.sortOrder`,
        // whose `didSet` re-runs `applyFilter()`. No local sort needed here (avoids a second,
        // competing sort path over the same list).
        .onChange(of: selection) { _, _ in
            showingPopover = false
            popoverPermissionID = nil
        }
    }

    // MARK: - Service icon color

    /// Returns a semantic color for the service icon based on privacy sensitivity category.
    private func serviceIconColor(_ key: String) -> Color {
        switch key {
        // High-sensitivity sensors
        case "kTCCServiceCamera", "kTCCServiceMicrophone",
             "kTCCServiceScreenCapture", "kTCCServiceListenEvent":
            return .red
        // Disk access
        case "kTCCServiceFullDiskAccess", "kTCCServiceSystemPolicyAllFiles",
             "kTCCServiceSystemPolicySysAdminFiles":
            return .orange
        // Personal / calendar / contacts
        case "kTCCServiceCalendar", "kTCCServiceReminders",
             "kTCCServiceContacts", "kTCCServiceAddressBook":
            return .blue
        // Photos & media
        case "kTCCServicePhotos", "kTCCServicePhotosAdd", "kTCCServiceMediaLibrary":
            return .pink
        // Health
        case "kTCCServiceHealthShare", "kTCCServiceHealthUpdate":
            return Color(red: 1.0, green: 0.18, blue: 0.33)
        // Location & tracking
        case "kTCCServiceLiverpool", "kTCCServiceUserTracking",
             "kTCCServiceNearbyInteraction":
            return .teal
        // Connectivity
        case "kTCCServiceBluetoothAlways", "kTCCServiceLocalNetwork":
            return Color(red: 0.0, green: 0.6, blue: 1.0)
        // Intelligence
        case "kTCCServiceSiri", "kTCCServiceSpeechRecognition":
            return .purple
        // Home
        case "kTCCServiceWillow":
            return .yellow
        // Focus, system, entertainment
        case "kTCCServiceFocus":
            return .indigo
        case "kTCCServiceGameCenterFriends":
            return .green
        default:
            return .secondary
        }
    }
}

// MARK: - BundleIDCell

/// Bundle ID cell: plain text (row click selects normally) + a small ⓘ icon
/// that is the *only* trigger for the lookup popover.
private struct BundleIDCell: View {
    let bundleID: String
    let isPopoverShown: Bool
    let onIconTap: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Text(bundleID)
                .lineLimit(1)
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(.secondary)

            // Only this icon opens the popover
            Button(action: onIconTap) {
                Image(systemName: "info.circle")
                    .font(.caption)
                    .foregroundStyle(isPopoverShown ? Color.accentColor : Color.secondary.opacity(0.4))
            }
            .buttonStyle(.plain)
            .help("Look up this bundle ID")
            .popover(
                isPresented: Binding(
                    get: { isPopoverShown },
                    set: { if !$0 { onDismiss() } }
                ),
                arrowEdge: .bottom
            ) {
                BundleIDPopover(bundleID: bundleID)
            }
        }
    }
}

// MARK: - AnimatedStatusBadge

/// Per-row status indicator. "Allowed" rows show a continuous breathing pulse;
/// "Denied" and "Limited" use static glyphs with their semantic color.
private struct AnimatedStatusBadge: View {

    let status: Permission.AuthStatus
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 5) {
            indicator
            Text(label)
                .font(.callout.weight(.medium))
        }
        .foregroundStyle(color)
        .onAppear { startPulse() }
    }

    // MARK: - Indicator glyph

    @ViewBuilder
    private var indicator: some View {
        switch status {
        case .allowed:
            ZStack {
                // Outer ring — fades in/out
                Circle()
                    .stroke(Color.green.opacity(pulse ? 0.0 : 0.45), lineWidth: 1.5)
                    .frame(width: 13, height: 13)
                    .scaleEffect(pulse ? 1.8 : 1.0)
                // Solid core
                Circle()
                    .fill(Color.green)
                    .frame(width: 8, height: 8)
            }
            .frame(width: 16, height: 16)

        case .denied:
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 11, weight: .bold))

        case .limited:
            Image(systemName: "minus.circle.fill")
                .font(.system(size: 11))
                .opacity(pulse ? 0.55 : 1.0)

        case .unknown:
            Image(systemName: "questionmark.circle")
                .font(.system(size: 11))
        }
    }

    // MARK: - Metadata

    private var label: String {
        switch status {
        case .allowed: return "Allowed"
        case .denied:  return "Denied"
        case .limited: return "Limited"
        case .unknown: return "Unknown"
        }
    }

    private var color: Color {
        switch status {
        case .allowed: return .green
        case .denied:  return .red
        case .limited: return .orange
        case .unknown: return .secondary
        }
    }

    // MARK: - Animation

    private func startPulse() {
        // Defer to the next run-loop cycle so the animation state change doesn't
        // fire inside NSTableView's cell-rendering delegate pass (avoids the
        // "reentrant operation" warning).
        DispatchQueue.main.async {
            switch status {
            case .allowed:
                withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: false)) {
                    pulse = true
                }
            case .limited:
                withAnimation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            default:
                break
            }
        }
    }
}
