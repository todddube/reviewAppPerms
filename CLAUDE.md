# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Run

All commands run from `ReviewAppPermsSwift/`:

```bash
# Run via Swift Package Manager
swift run ReviewAppPermsApp

# Run tests
swift test

# Run a single test file
swift test --filter AppResolverTests

# Build only (no run)
swift build

# Regenerate the Xcode project after adding/removing source files
python3 generate_xcodeproj.py

# Regenerate the app icon PNGs (blue→indigo squircle + shield.checkered)
swift generate_appicon.swift
```

The app icon lives in `ReviewAppPerms/Assets.xcassets/AppIcon.appiconset/` and is generated from code by `generate_appicon.swift` — re-run it to change the icon art. `generate_xcodeproj.py`'s `APPICON_CONTENTS` must keep the same filenames.

Open `ReviewAppPermsSwift/ReviewAppPerms.xcodeproj` in Xcode for IDE-based development. The `.xcodeproj` is generated from `generate_xcodeproj.py` — re-run it whenever source files are added or removed.

**Runtime requirement:** The app needs Full Disk Access to read TCC databases. Grant it in System Settings → Privacy & Security → Full Disk Access. The app prompts for this on first launch.

## Architecture

**ReviewAppPerms** is a native macOS utility that reads, displays, and revokes macOS TCC (Transparency, Consent & Control) privacy permissions. It has no external Swift package dependencies — only SQLite3 (system) and AppKit/SwiftUI.

### Data flow

```
TCCReader → PermissionManager → PermissionsViewModel → SwiftUI Views
              ↑                        ↑
          AppResolver            PermissionCache
```

1. **`TCCReader`** — Copies TCC SQLite databases to a temp file (avoids locking) and queries them. Reads from both `~/Library/Application Support/com.apple.TCC/TCC.db` (user) and `/Library/Application Support/com.apple.TCC/TCC.db` (system).

2. **`AppResolver`** — Converts bundle IDs → app name + path via `NSWorkspace`. Results are in-memory cached; cleared on forced reload.

3. **`PermissionManager`** — Orchestrates loading, deduplication across user/system DBs (keyed by `clientType:bundleID:serviceKey`, keeping the most recently modified record), sorting, and permission revocation via `/usr/bin/tccutil reset <Service> <BundleID>`. Triggers reload after revocation.

4. **`PermissionCache`** — 5-minute TTL disk cache at `~/Library/Caches/reviewAppPerms/permissions_cache.json`. Skipped on forced reload.

5. **`PermissionsViewModel`** — `@MainActor @Observable` class that drives the UI: filtering (search text, service, status), sorting, statistics (total/granted/denied/missing counts). Views own it via `@State` and derive bindings with a local `@Bindable`. Sorting is owned solely here (the `sortOrder` `didSet` re-runs `applyFilter()`).

### Two build targets

- **`ReviewAppPermsApp`** — executable entry point (`ReviewAppPermsApp.swift`), sets up `NSApplication` delegate
- **`ReviewAppPerms`** — library target containing all models, services, ViewModels, and Views

### Key models

- **`Permission`** — core data model: bundle ID, service, auth status, auth reason, timestamps, source DB
- **`ServiceDefinitions`** — maps TCC service string keys → display names, SF Symbols icons, `tccutil` reset names, System Settings pane URLs

### View hierarchy

```
StartupView (Full Disk Access check)
  └── ContentView (main window)
        ├── PermissionsTableView (list with search/filter toolbar)
        └── DetailPanel (two-column detail for selected permission)
              ├── BundleIDPopover (ⓘ button → bundle ID search)
              └── ConfirmationSheet (revoke confirmation)
```

## Key constraints

- **macOS 26+** minimum deployment target (`Package.swift` → `.macOS(.v26)`)
- **Swift 6.2+ / Xcode 26+** required (`Package.swift` → `// swift-tools-version: 6.2`; built and tested with the Swift 6.3 toolchain in Xcode 26.4)
- The minimum OS/Swift version is declared in **four** places that must stay in sync: `Package.swift`, `generate_xcodeproj.py` (`MACOSX_DEPLOYMENT_TARGET` / `SWIFT_VERSION`), `ReviewAppPerms/Info.plist` (`LSMinimumSystemVersion`), and this file. Re-run `generate_xcodeproj.py` after changing the generator so the `.xcodeproj` picks up the new values.
- **No entitlements needed** — Full Disk Access is user-granted at runtime, not declared as an entitlement. The app is **not** sandboxed (App Sandbox is incompatible with reading the TCC databases). Hardened Runtime is enabled.
- TCC database reads must copy to a temp file first; direct reads fail due to SQLite locking
- `tccutil reset` requires the exact service name from `ServiceDefinitions`, not the display name
