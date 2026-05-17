import SwiftUI

public struct ContentView: View {

    public init() {}

    @StateObject private var viewModel = PermissionsViewModel()

    // MARK: - Local state

    @State private var showMissingOnly = false
    @State private var showRevokeConfirmation = false
    @State private var showDeleteOrphanedConfirmation = false
    @State private var toastMessage: String? = nil
    @State private var toastIsError = false
    @State private var hasAutoSized = false

    // MARK: - Body

    public var body: some View {
        VStack(spacing: 0) {

            // Full-disk-access warning banner
            if !viewModel.errors.isEmpty {
                errorBanner
            }

            // Toolbar + search bar
            toolbarArea

            // Filter bar
            filterBar

            // Stats bar
            statsBar

            // Main content area: table + detail panel
            VSplitView {
                tableArea
                    .frame(minHeight: 200)

                if let selected = viewModel.selectedPermission {
                    DetailPanel(permission: selected)
                        .frame(minHeight: 220)
                } else {
                    emptyDetailPlaceholder
                        .frame(minHeight: 60, maxHeight: 90)
                }
            }
        }
        .frame(minWidth: 960, minHeight: 600)
        .overlay(alignment: .bottom) {
            toastOverlay
        }
        .task {
            await viewModel.loadPermissions()
        }
        .onChange(of: viewModel.isLoading) { loading in
            if !loading && !viewModel.permissions.isEmpty {
                // Defer past the current render cycle to avoid re-entering NSTableView's delegate
                DispatchQueue.main.async { fitWindowToColumns() }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .fullDiskAccessGranted)) { _ in
            Task { await viewModel.reload() }
        }
        // Revoke confirmation sheet
        .sheet(isPresented: $showRevokeConfirmation) {
            revokeSheet
        }
        // Delete orphaned confirmation sheet
        .sheet(isPresented: $showDeleteOrphanedConfirmation) {
            deleteOrphanedSheet
        }
    }

    // MARK: - Subviews

    private var errorBanner: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(viewModel.errors, id: \.self) { err in
                HStack(spacing: 6) {
                    Image(systemName: "lock.shield.fill")
                    Text(err)
                        .font(.callout)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.red.opacity(0.85))
        .foregroundStyle(.white)
    }

    private var toolbarArea: some View {
        HStack(spacing: 8) {

            // Search field
            HStack(spacing: 4) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Filter by app name, service, bundle ID, or status…", text: $viewModel.filterText)
                    .textFieldStyle(.plain)
                if !viewModel.filterText.isEmpty {
                    Button {
                        viewModel.filterText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor), lineWidth: 1))

            Divider().frame(height: 22)

            // Missing Only toggle
            Toggle(isOn: $showMissingOnly) {
                Label("Missing Only", systemImage: "exclamationmark.triangle")
            }
            .toggleStyle(.button)
            .help("Show only entries where the app path no longer exists")
            .onChange(of: showMissingOnly) { newValue in
                if newValue {
                    viewModel.filterText = "missing"
                } else if viewModel.filterText == "missing" {
                    viewModel.filterText = ""
                }
            }
            .onChange(of: viewModel.filterText) { newValue in
                showMissingOnly = (newValue == "missing")
            }

            Divider().frame(height: 22)

            // Revoke button
            Button {
                guard viewModel.selectedPermission != nil else {
                    showToast("Select a row first", isError: true)
                    return
                }
                showRevokeConfirmation = true
            } label: {
                Label("Revoke", systemImage: "minus.circle")
            }
            .help("Revoke the selected permission via tccutil")
            .disabled(viewModel.selectedPermission == nil)

            // Delete orphaned button
            Button {
                guard !viewModel.orphanedPermissions.isEmpty else {
                    showToast("No orphaned permissions found", isError: false)
                    return
                }
                showDeleteOrphanedConfirmation = true
            } label: {
                Label("Delete Orphaned", systemImage: "trash")
            }
            .help("Revoke all permissions for apps that no longer exist")

            // Open System Settings button
            Button {
                guard let selected = viewModel.selectedPermission else {
                    showToast("Select a row first", isError: true)
                    return
                }
                PermissionManager.shared.openSystemSettings(for: selected)
            } label: {
                Label("System Settings", systemImage: "gearshape")
            }
            .help("Open the relevant System Settings privacy pane")
            .disabled(viewModel.selectedPermission == nil)

            Divider().frame(height: 22)

            // Reload button
            Button {
                Task { await viewModel.reload() }
            } label: {
                if viewModel.isLoading {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Label("Reload", systemImage: "arrow.clockwise")
                }
            }
            .help("Clear cache and re-read TCC databases")
            .disabled(viewModel.isLoading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay(alignment: .bottom) {
            Divider()
        }
    }

    private var filterBar: some View {
        HStack(spacing: 12) {

            // Status chips
            HStack(spacing: 4) {
                Text("Status:")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                statusChip("All", icon: "circle.grid.2x2", status: nil, color: .primary)
                statusChip("Allowed", icon: "checkmark.circle.fill", status: .allowed, color: .green)
                statusChip("Denied", icon: "xmark.circle.fill", status: .denied, color: .red)
                statusChip("Limited", icon: "minus.circle.fill", status: .limited, color: .yellow)
            }

            Divider().frame(height: 22)

            // Service picker
            HStack(spacing: 4) {
                Text("Service:")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Picker("", selection: $viewModel.serviceFilter) {
                    Text("All").tag(nil as String?)
                    Divider()
                    ForEach(viewModel.uniqueServiceNames, id: \.self) { name in
                        Text(name).tag(name as String?)
                    }
                }
                .labelsHidden()
                .frame(width: 160)
            }

            Divider().frame(height: 22)

            // App picker
            HStack(spacing: 4) {
                Text("App:")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Picker("", selection: $viewModel.appNameFilter) {
                    Text("All").tag(nil as String?)
                    Divider()
                    ForEach(viewModel.uniqueAppNames, id: \.self) { name in
                        Text(name).tag(name as String?)
                    }
                }
                .labelsHidden()
                .frame(width: 180)
            }

            Spacer()

            if viewModel.hasActiveFilters {
                Button {
                    viewModel.clearFilters()
                } label: {
                    Label("Clear Filters", systemImage: "xmark.circle")
                        .font(.callout)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.5))
        .overlay(alignment: .bottom) { Divider() }
    }

    private func statusChip(_ label: String, icon: String, status: Permission.AuthStatus?, color: Color) -> some View {
        let isSelected = viewModel.statusFilter == status
        return Button {
            viewModel.statusFilter = isSelected && status != nil ? nil : status
        } label: {
            Label(label, systemImage: icon)
                .font(.callout)
        }
        .buttonStyle(.bordered)
        .tint(isSelected ? color : nil)
    }

    private var statsBar: some View {
        HStack(spacing: 12) {
            let s = viewModel.stats

            if viewModel.filterText.isEmpty && !viewModel.hasActiveFilters {
                Text("\(s.total) total entries")
                    .foregroundStyle(.secondary)
            } else {
                Text("\(s.showing) / \(s.total) entries")
                    .foregroundStyle(.secondary)
            }

            Divider().frame(height: 12)

            Label("\(s.allowed) allowed", systemImage: "circle.fill")
                .foregroundStyle(.green)
                .font(.callout)

            Label("\(s.denied) denied", systemImage: "xmark")
                .foregroundStyle(.red)
                .font(.callout)

            Label("\(s.limited) limited", systemImage: "circle.lefthalf.filled")
                .foregroundStyle(.yellow)
                .font(.callout)

            if s.missingPaths > 0 {
                Divider().frame(height: 12)
                Label("\(s.missingPaths) missing path\(s.missingPaths == 1 ? "" : "s")",
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.callout)
            }

            Spacer()

            if let fetchedAt = viewModel.fetchedAt {
                let fmt: DateFormatter = {
                    let f = DateFormatter()
                    f.dateFormat = "HH:mm:ss"
                    return f
                }()
                Text(viewModel.fromCache ? "cached \(fmt.string(from: fetchedAt))" : "fetched \(fmt.string(from: fetchedAt))")
                    .foregroundStyle(.secondary)
                    .font(.callout)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.8))
        .overlay(alignment: .bottom) { Divider() }
    }

    private var tableArea: some View {
        PermissionsTableView(
            permissions: $viewModel.filteredPermissions,
            selection: Binding(
                get: { viewModel.selectedPermission?.id },
                set: { newID in
                    viewModel.selectedPermission = viewModel.filteredPermissions.first { $0.id == newID }
                }
            ),
            sortOrder: $viewModel.sortOrder
        )
        .overlay {
            if viewModel.isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Loading permissions…")
                        .foregroundStyle(.secondary)
                }
                .padding(24)
                .background(.regularMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            } else if viewModel.filteredPermissions.isEmpty && !viewModel.permissions.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text("No matching entries")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    Text("Try adjusting your filters or search term.")
                        .foregroundStyle(.secondary)
                    if viewModel.hasActiveFilters {
                        Button("Clear Filters") {
                            viewModel.clearFilters()
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.permissions.isEmpty && !viewModel.isLoading {
                VStack(spacing: 8) {
                    Image(systemName: "lock.shield")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text("No Permissions Found")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    Text("No TCC entries could be read. Make sure this app has Full Disk Access.")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var emptyDetailPlaceholder: some View {
        HStack {
            Image(systemName: "arrow.up")
                .foregroundStyle(.secondary)
            Text("Select a row to view details")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.5))
    }

    // MARK: - Sheets

    @ViewBuilder
    private var revokeSheet: some View {
        if let perm = viewModel.selectedPermission {
            if perm.tccutilService == nil {
                ConfirmationSheet(
                    title: "Cannot Revoke",
                    message: "'\(perm.serviceName)' is not supported by tccutil and cannot be revoked from the command line.",
                    confirmLabel: "OK",
                    onConfirm: { showRevokeConfirmation = false },
                    onCancel: { showRevokeConfirmation = false }
                )
            } else {
                ConfirmationSheet(
                    title: "Revoke Permission",
                    message: "Remove \(perm.serviceName) access from \(perm.appName) (\(perm.bundleID))?\n\nThe app will need to request permission again next time it uses this service.",
                    confirmLabel: "Yes, Revoke",
                    onConfirm: {
                        showRevokeConfirmation = false
                        performRevoke(perm)
                    },
                    onCancel: { showRevokeConfirmation = false }
                )
            }
        }
    }

    @ViewBuilder
    private var deleteOrphanedSheet: some View {
        let orphans = viewModel.orphanedPermissions
        let actionable = orphans.filter { $0.tccutilService != nil }
        let skipped = orphans.filter { $0.tccutilService == nil }
        let skipNote = skipped.isEmpty ? "" : "\n\n\(skipped.count) entr\(skipped.count == 1 ? "y" : "ies") cannot be removed via tccutil and will be skipped."

        ConfirmationSheet(
            title: "Delete All Orphaned Permissions",
            message: "\(actionable.count) permission\(actionable.count == 1 ? "" : "s") found for apps with missing paths.\n\nThese apps appear to be uninstalled or moved. All orphaned TCC entries will be removed.\(skipNote)",
            confirmLabel: "Yes, Delete All (\(actionable.count))",
            onConfirm: {
                showDeleteOrphanedConfirmation = false
                performDeleteOrphaned()
            },
            onCancel: { showDeleteOrphanedConfirmation = false }
        )
    }

    // MARK: - Toast overlay

    @ViewBuilder
    private var toastOverlay: some View {
        if let msg = toastMessage {
            HStack(spacing: 8) {
                Image(systemName: toastIsError ? "xmark.circle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(toastIsError ? .red : .green)
                Text(msg)
                    .font(.callout)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .shadow(radius: 4)
            .padding(.bottom, 16)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: - Actions

    /// Animates the window wider the first time data loads, if it's narrower than all columns need.
    private func fitWindowToColumns() {
        guard !hasAutoSized else { return }
        hasAutoSized = true

        let idealWidth: CGFloat = 1100
        guard let window = NSApp.keyWindow ?? NSApp.mainWindow,
              window.frame.width < idealWidth else { return }

        var frame = window.frame
        let delta = idealWidth - frame.width
        // Expand from center; clamp so the window stays on-screen
        frame.origin.x = max(0, frame.origin.x - delta / 2)
        frame.size.width = idealWidth

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.28
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            window.animator().setFrame(frame, display: true)
        }
    }

    private func performRevoke(_ permission: Permission) {
        do {
            try PermissionManager.shared.revokePermission(permission)
            showToast("Revoked \(permission.serviceName) for \(permission.appName)", isError: false)
            Task { await viewModel.reload() }
        } catch {
            showToast(error.localizedDescription, isError: true)
        }
    }

    private func performDeleteOrphaned() {
        let result = PermissionManager.shared.revokeAllOrphaned(viewModel.permissions)
        if result.failed.isEmpty {
            showToast("Removed \(result.succeeded) orphaned permission\(result.succeeded == 1 ? "" : "s")", isError: false)
        } else {
            showToast("Removed \(result.succeeded), failed: \(result.failed.joined(separator: ", "))", isError: true)
        }
        Task { await viewModel.reload() }
    }

    private func showToast(_ message: String, isError: Bool) {
        withAnimation {
            toastMessage = message
            toastIsError = isError
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            withAnimation {
                toastMessage = nil
            }
        }
    }
}

#Preview {
    ContentView()
        .frame(width: 1000, height: 700)
}
