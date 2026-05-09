# macOS App Permission Manager

An interactive terminal TUI for viewing and managing macOS privacy permissions (TCC — Transparency, Consent & Control). See every app that has access to Calendar, Reminders, Camera, Microphone, Screen Recording, Contacts, and more — then revoke permissions in one keystroke.

![Python](https://img.shields.io/badge/python-3.10%2B-blue) ![macOS](https://img.shields.io/badge/macOS-13%2B-lightgrey) ![License](https://img.shields.io/badge/license-MIT-green)

## Features

- **Full permission inventory** — reads both the user-level and system-level TCC databases
- **Rich detail panel** — app name, bundle ID, full path, service key, last-modified timestamp, and the exact `tccutil` command to revoke
- **Live filter** — type anywhere to instantly filter by app name, service, bundle ID, path, or status
- **One-key revoke** — press `r` on any row, confirm, and `tccutil` removes the permission; the app must request it again next launch
- **Jump to System Settings** — press `o` to open the exact Privacy pane for the selected service
- **Keyboard-first** — fully navigable without a mouse

## Prerequisites

### 1. Python 3.10+

```bash
python3 --version
```

### 2. Full Disk Access for Terminal

macOS protects the TCC databases with SIP. You must grant **Full Disk Access** to Terminal (or whichever terminal emulator you use) before the tool can read them.

**System Settings → Privacy & Security → Full Disk Access → add Terminal**

Without this, the user-level database will be readable but the system-level one will not.

## Installation

```bash
git clone https://github.com/yourusername/reviewAppPerms.git
cd reviewAppPerms
pip3 install -r requirements.txt
```

## Usage

```bash
python3 review_perms.py
```

## Keyboard Shortcuts

| Key      | Action                                        |
|----------|-----------------------------------------------|
| `↑` `↓`  | Navigate rows (detail panel updates live)     |
| `f`      | Focus the filter input                        |
| `Esc`    | Clear filter / return focus to table          |
| `r`      | Revoke permission for selected row            |
| `o`      | Open System Settings to the matching pane     |
| `d`      | Toggle the detail panel on/off                |
| `Ctrl+R` | Reload all permissions from disk              |
| `q`      | Quit                                          |

## How It Works

macOS stores privacy permissions in SQLite databases called TCC (Transparency, Consent & Control):

| Database | Location |
|----------|----------|
| User     | `~/Library/Application Support/com.apple.TCC/TCC.db` |
| System   | `/Library/Application Support/com.apple.TCC/TCC.db`  |

This tool copies each database to a temporary file (to avoid locking issues), reads the `access` table, resolves bundle IDs to human-readable app names and paths via Spotlight (`mdfind`), and renders everything in a Textual TUI.

Revoking a permission calls:
```bash
tccutil reset <ServiceName> <BundleID>
```

## Covered Services

| Service | Service | Service |
|---------|---------|---------|
| Calendar | Reminders | Contacts |
| Photos | Camera | Microphone |
| Screen Recording | Accessibility | Full Disk Access |
| Bluetooth | Input Monitoring | Automation |
| Developer Tools | Focus | Media & Apple Music |
| Location Services | Local Network | Siri & Dictation |
| App Tracking | Home | Speech Recognition |
| Downloads / Desktop / Documents Folders | Removable Volumes | iCloud |

## Limitations

- Revoking system-level entries (Source: System) may require `sudo` depending on macOS version.
- Some services (e.g. Location) are managed by a separate daemon and may not be fully controllable via `tccutil`.
- `tccutil reset` resets the permission entirely — the app will re-prompt next use. There is no macOS CLI to set a permission to "denied" without user interaction.

## License

MIT
