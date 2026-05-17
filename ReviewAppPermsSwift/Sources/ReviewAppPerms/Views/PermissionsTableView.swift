import SwiftUI

/// Displays the permission list in a sortable, selectable `Table`.
struct PermissionsTableView: View {

    @Binding var permissions: [Permission]
    @Binding var selection: Permission.ID?
    @Binding var sortOrder: [KeyPathComparator<Permission>]

    @State private var popoverBundleID: String? = nil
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
                    isPopoverShown: popoverBundleID == perm.bundleID && showingPopover,
                    onIconTap: {
                        if popoverBundleID == perm.bundleID && showingPopover {
                            showingPopover = false
                        } else {
                            popoverBundleID = perm.bundleID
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
        .onChange(of: sortOrder) { newOrder in
            // Defer to break the NSTableView delegate reentrancy cycle
            DispatchQueue.main.async {
                permissions.sort(using: newOrder)
            }
        }
        // Dismiss the popover whenever the selected row changes
        .onChange(of: selection) { _ in
            showingPopover = false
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
