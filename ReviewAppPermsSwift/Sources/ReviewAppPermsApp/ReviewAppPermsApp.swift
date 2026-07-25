import SwiftUI
import AppKit
import Observation
// In a SwiftPM build ReviewAppPerms is a separate library module; in the
// standalone Xcode build all sources share one module so no import is needed.
#if SWIFT_PACKAGE
import ReviewAppPerms
#endif

@main
struct ReviewAppPermsApp: App {

    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @State private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .environment(appState)
                .frame(minWidth: 960, minHeight: 600)
        }
        .defaultSize(width: 1100, height: 720)
        .windowToolbarStyle(.unifiedCompact(showsTitle: true))
        .commands {
            // Remove New Window / New Tab items — single-window utility
            CommandGroup(replacing: .newItem) {}

            // Replace the default About panel with our custom startup screen
            CommandGroup(replacing: .appInfo) {
                Button("About \(AppInfo.name)…") {
                    appState.showAbout = true
                }
            }
        }
    }
}

// MARK: - App State

@Observable
final class AppState {
    var showAbout = true
}

// MARK: - Root View

/// Thin wrapper so @State for the about sheet lives in a View (not the App struct).
struct AppRootView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var appState = appState
        ContentView()
            .sheet(isPresented: $appState.showAbout) {
                StartupView()
            }
    }
}

// MARK: - App Delegate

final class AppDelegate: NSObject, NSApplicationDelegate {

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        setDockIcon()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    // MARK: - Dock icon

    /// Renders a rounded-rect macOS-style icon from an SF Symbol so the app has
    /// a recognisable dock presence without needing a bundled .icns file.
    @MainActor
    private func setDockIcon() {
        let size = NSSize(width: 512, height: 512)
        let image = NSImage(size: size, flipped: false) { rect in
            // Rounded rect background with blue → indigo gradient
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let inset = rect.insetBy(dx: 20, dy: 20)
            let radius: CGFloat = inset.width * 0.22
            let path = CGPath(
                roundedRect: inset,
                cornerWidth: radius, cornerHeight: radius,
                transform: nil
            )
            ctx.addPath(path)
            ctx.clip()

            let colors = [NSColor.systemBlue.cgColor, NSColor.systemIndigo.cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                            colors: colors,
                                            locations: [0, 1]) else { return false }
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: inset.minX, y: inset.maxY),
                end:   CGPoint(x: inset.maxX, y: inset.minY),
                options: []
            )

            // Symbol overlay
            let config = NSImage.SymbolConfiguration(pointSize: 280, weight: .medium)
                .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
            if let symbol = NSImage(systemSymbolName: "shield.checkered", accessibilityDescription: nil),
               let configured = symbol.withSymbolConfiguration(config) {
                let symSize = configured.size
                let origin = CGPoint(
                    x: (size.width  - symSize.width)  / 2,
                    y: (size.height - symSize.height) / 2
                )
                configured.draw(at: origin, from: .zero, operation: .sourceOver, fraction: 1.0)
            }
            return true
        }
        NSApp.applicationIconImage = image
    }
}
