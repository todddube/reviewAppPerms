import SwiftUI
import AppKit
import Observation

// MARK: - Model

/// Information gathered about a bundle identifier via LaunchServices + Spotlight.
struct BundleInfo {
    var appName: String
    var appPath: String
    var version: String?
    var developer: String?
    var iconImage: NSImage?
    var spotlightMatches: [SpotlightMatch]

    struct SpotlightMatch: Identifiable {
        let id = UUID()
        let path: String
        let name: String
    }
}

// MARK: - ViewModel

@MainActor
@Observable
final class BundleInfoViewModel {

    enum Phase {
        case idle
        case searching
        case done(BundleInfo)
        case failed(String)
    }

    var phase: Phase = .idle

    func lookup(_ bundleID: String) {
        phase = .searching

        Task.detached(priority: .userInitiated) { [weak self] in
            let info = await Self.gather(bundleID: bundleID)
            await MainActor.run { [weak self] in
                self?.phase = .done(info)
            }
        }
    }

    // MARK: - Gather

    private static func gather(bundleID: String) async -> BundleInfo {
        // Primary: LaunchServices
        let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
        let appName: String
        let appPath: String
        var version: String?
        var developer: String?
        var iconImage: NSImage?

        if let url = appURL {
            appName = url.deletingPathExtension().lastPathComponent
            appPath = url.path

            // Read Info.plist from the app bundle
            let infoPlistURL = url.appendingPathComponent("Contents/Info.plist")
            if let dict = NSDictionary(contentsOf: infoPlistURL) as? [String: Any] {
                version  = (dict["CFBundleShortVersionString"] as? String)
                         ?? (dict["CFBundleVersion"] as? String)
                developer = dict["NSHumanReadableCopyright"] as? String
            }

            // App icon
            iconImage = NSWorkspace.shared.icon(forFile: url.path)
        } else {
            appName = AppResolver.displayName(fromBundleID: bundleID)
            appPath = "Not installed"
        }

        // Spotlight: find all copies of this bundle on disk
        let matches = spotlightSearch(bundleID: bundleID)

        return BundleInfo(
            appName: appName,
            appPath: appPath,
            version: version,
            developer: sanitiseCopyright(developer),
            iconImage: iconImage,
            spotlightMatches: matches
        )
    }

    private static func spotlightSearch(bundleID: String) -> [BundleInfo.SpotlightMatch] {
        // Escape backslashes and quotes so a bundle ID containing `"` can't alter the metadata
        // query. (mdfind runs via an argument array, so there's no shell-injection risk — this
        // only prevents the value from breaking out of the quoted query literal.)
        let escaped = bundleID
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")

        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/mdfind")
        task.arguments = ["kMDItemCFBundleIdentifier == \"\(escaped)\""]

        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()

        do {
            try task.run()
        } catch {
            AppLog.lookup.error("mdfind failed to launch: \(error.localizedDescription, privacy: .public)")
            return []
        }
        task.waitUntilExit()

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let output = String(data: data, encoding: .utf8) ?? ""

        return output
            .split(separator: "\n")
            .map(String.init)
            .filter { !$0.isEmpty }
            .map { path in
                let name = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
                return BundleInfo.SpotlightMatch(path: path, name: name)
            }
    }

    private static func sanitiseCopyright(_ raw: String?) -> String? {
        guard let s = raw, !s.isEmpty else { return nil }
        // Strip leading "Copyright " and trailing punctuation for compact display
        return s
            .replacingOccurrences(of: "Copyright © ", with: "© ")
            .replacingOccurrences(of: "Copyright (c) ", with: "© ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Popover View

/// Bubble popover shown when the user clicks a Bundle ID cell.
struct BundleIDPopover: View {

    let bundleID: String
    @State private var vm = BundleInfoViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            content
        }
        .frame(width: 360)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear { vm.lookup(bundleID) }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            appIcon
            VStack(alignment: .leading, spacing: 2) {
                Text(displayName)
                    .font(.headline)
                    .lineLimit(1)
                Text(bundleID)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .textSelection(.enabled)
            }
            Spacer()
        }
        .padding(14)
    }

    @ViewBuilder
    private var appIcon: some View {
        if case .done(let info) = vm.phase, let img = info.iconImage {
            Image(nsImage: img)
                .resizable()
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
                .frame(width: 44, height: 44)
                .overlay(
                    Image(systemName: "app.fill")
                        .foregroundStyle(.secondary)
                        .font(.title2)
                )
        }
    }

    private var displayName: String {
        if case .done(let info) = vm.phase { return info.appName }
        return "Looking up…"
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        switch vm.phase {
        case .idle:
            EmptyView()

        case .searching:
            searchingView

        case .done(let info):
            infoView(info)

        case .failed(let msg):
            Text(msg)
                .foregroundStyle(.red)
                .padding(14)
        }
    }

    // MARK: - Searching

    private var searchingView: some View {
        HStack(spacing: 10) {
            SearchingIndicator()
            Text("Searching…")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Info

    private func infoView(_ info: BundleInfo) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            // Key fields
            VStack(alignment: .leading, spacing: 6) {
                infoRow("Path",      value: info.appPath,  mono: true)
                if let v = info.version  { infoRow("Version", value: v) }
                if let d = info.developer { infoRow("Credit",  value: d) }
            }
            .padding(14)
            .transition(.opacity.combined(with: .move(edge: .top)))

            // Spotlight matches
            if !info.spotlightMatches.isEmpty {
                Divider()
                spotlightSection(info.spotlightMatches)
            }

            // Action buttons
            Divider()
            actionRow(info)
        }
        .animation(.easeOut(duration: 0.25), value: info.spotlightMatches.count)
    }

    private func infoRow(_ label: String, value: String, mono: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 0) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 54, alignment: .leading)
            if mono {
                Text(value)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(value == "Not installed" ? .red : .primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            } else {
                Text(value)
                    .font(.caption)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func spotlightSection(_ matches: [BundleInfo.SpotlightMatch]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("\(matches.count) install\(matches.count == 1 ? "" : "s") found by Spotlight",
                  systemImage: "magnifyingglass")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            ForEach(matches) { match in
                HStack(spacing: 6) {
                    Image(systemName: "app.fill")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(match.path)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                    Spacer()
                    Button {
                        NSWorkspace.shared.selectFile(match.path, inFileViewerRootedAtPath: "")
                    } label: {
                        Image(systemName: "folder")
                            .font(.caption2)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Reveal in Finder")
                }
            }
        }
        .padding(14)
    }

    private func actionRow(_ info: BundleInfo) -> some View {
        HStack(spacing: 8) {
            if info.appPath != "Not installed" {
                Button {
                    NSWorkspace.shared.selectFile(info.appPath, inFileViewerRootedAtPath: "")
                } label: {
                    Label("Reveal", systemImage: "folder")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
            }

            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(bundleID, forType: .string)
            } label: {
                Label("Copy ID", systemImage: "doc.on.doc")
                    .font(.caption)
            }
            .buttonStyle(.bordered)

            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

// MARK: - SearchingIndicator

/// Animated magnifying glass + dots to indicate an active lookup.
private struct SearchingIndicator: View {
    @State private var rotation: Double = 0
    @State private var dotPhase: Int = 0

    private let timer = Timer.publish(every: 0.4, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "magnifyingglass")
                .font(.callout)
                .foregroundStyle(.secondary)
                .rotationEffect(.degrees(rotation))

            HStack(spacing: 3) {
                ForEach(0..<3) { i in
                    Circle()
                        .fill(Color.secondary)
                        .frame(width: 5, height: 5)
                        .opacity(dotPhase == i ? 1.0 : 0.25)
                        .scaleEffect(dotPhase == i ? 1.15 : 0.85)
                        .animation(.easeInOut(duration: 0.3), value: dotPhase)
                }
            }
        }
        .onReceive(timer) { _ in
            withAnimation {
                rotation = (rotation + 20).truncatingRemainder(dividingBy: 360)
                dotPhase = (dotPhase + 1) % 3
            }
        }
    }
}
