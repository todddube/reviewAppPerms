# ReviewAppPerms — macOS TCC Permission Manager (Swift/SwiftUI)

A native macOS application for viewing and managing TCC (Transparency, Consent, and Control)
privacy permissions. This is a full Swift/SwiftUI reimplementation of the Python Textual TUI
version, built as an SPM package so it opens directly in Xcode.

---

## Requirements

- macOS 13 Ventura or later
- Xcode 15 or later (for the Swift 5.9 package)
- **Full Disk Access** granted to the built app (or to Xcode during development)

> Without Full Disk Access the System TCC database at
> `/Library/Application Support/com.apple.TCC/TCC.db` cannot be read.
> The app will show a red warning banner and fall back to the user database only.

---

## Opening in Xcode

1. Clone or download the repository.
2. In Xcode choose **File › Open…**
3. Navigate to `ReviewAppPermsSwift/` and select **Package.swift**.
4. Xcode resolves the package and opens the project automatically.
5. Select the **ReviewAppPerms** scheme and press **Run** (⌘R).

The app does not require sandboxing — leave entitlements at their defaults for full access
to the TCC databases and `tccutil`.

---

## Building from the Command Line

```bash
cd ReviewAppPermsSwift
swift build -c release
.build/release/ReviewAppPerms
```

Run tests:

```bash
swift test
```

---

## Architecture

The project is structured as two targets inside one SPM package:

### `ReviewAppPermsKit` (library target)

All business logic is in this testable library. Public types:

| File | Responsibility |
|---|---|
| `Models/Permission.swift` | Data model: one TCC row, computed properties |
| `Models/ServiceDefinitions.swift` | Three static dictionaries mapping TCC keys |
| `Services/TCCReader.swift` | Reads a TCC SQLite database via `SQLite3` |
| `Services/AppResolver.swift` | Resolves bundle IDs → app name/path via `mdfind` |
| `Services/PermissionCache.swift` | 5-minute JSON cache in `~/Library/Caches` |
| `Services/PermissionManager.swift` | Orchestrates load, deduplicate, revoke, settings |
| `ViewModels/PermissionsViewModel.swift` | `@MainActor ObservableObject` for the UI |

### `ReviewAppPerms` (executable target)

SwiftUI views that depend on `ReviewAppPermsKit`:

| File | Responsibility |
|---|---|
| `ReviewAppPermsApp.swift` | `@main` entry point, window scene |
| `Views/ContentView.swift` | Root view: toolbar, stats bar, table, detail |
| `Views/PermissionsTableView.swift` | Sortable `Table` with all six columns |
| `Views/DetailPanel.swift` | Full detail for the selected permission row |
| `Views/ConfirmationSheet.swift` | Reusable destructive-action confirmation sheet |

---

## Features

- Reads both **User** (`~/Library/...`) and **System** (`/Library/...`) TCC databases
- Copies the live DB to a temp file before opening to avoid locking
- Resolves bundle IDs to app names/paths using Spotlight (`mdfind`)
- Caches results as JSON for 5 minutes to speed up repeated launches
- Displays a sortable table with columns:
  - App Name (with ⚠ badge for orphaned entries)
  - Service (emoji icon + human name)
  - Status (● Allowed / ✕ Denied / ◐ Limited, colour-coded)
  - Bundle ID
  - Last Modified
  - Source (User / System)
- Live filter bar — search by app name, service, bundle ID, path, or status
  - Type `missing` to show only orphaned entries
- Detail panel shows full information for the selected row
- Flags apps with missing paths in both the table and the detail panel
- **Revoke** a single permission via `tccutil reset <service> <bundleID>`
- **Delete All Orphaned** — bulk-revokes every stale TCC entry in one click
- **Open System Settings** — jumps to the exact Privacy pane for the service
- Red warning banner when Full Disk Access errors are present
- Stats bar: total entries, allowed / denied / limited counts, missing-path count, cache timestamp

---

## Toolbar Actions

| Button | Action |
|---|---|
| Filter field | Live-filter the table |
| Missing Only toggle | Shortcut for typing "missing" |
| Revoke | Calls `tccutil reset` for the selected row |
| Delete Orphaned | Bulk-revokes all entries with missing paths |
| System Settings | Opens the relevant Privacy pane |
| Reload | Clears cache and re-reads TCC databases |

---

## Tests

Tests live in `Tests/ReviewAppPermsTests/` and use `@testable import ReviewAppPermsKit`.

| Test file | Coverage |
|---|---|
| `PermissionTests.swift` | `isPathValid`, `authStatus`, `modifiedString`, `rowKey`, `tccutilService`, `settingsURL` |
| `ServiceDefinitionsTests.swift` | All three dictionaries for key presence, value correctness, URL safety |
| `PermissionCacheTests.swift` | Save/load roundtrip, TTL freshness, invalidate, missing-file behaviour |
| `AppResolverTests.swift` | `clientType==1` path derivation, fallback naming, cache reuse |

Run with:

```bash
swift test
```

---

## TCC Database Access Notes

macOS protects TCC databases under SIP (System Integrity Protection). To read them:

- The running process must have **Full Disk Access** — grant it in
  **System Settings › Privacy & Security › Full Disk Access**.
- During development, grant Full Disk Access to **Xcode** or the built binary directly.
- The app copies the database to a temporary file before opening it with SQLite,
  which prevents interfering with the live TCC daemon.
- `tccutil` requires no special privileges to reset permissions for third-party apps,
  but may fail for system services.

---

## License

MIT — see `LICENSE` in the repository root.
