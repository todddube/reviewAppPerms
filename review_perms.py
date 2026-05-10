#!/usr/bin/env python3
"""
macOS App Permission Manager
Interactive TUI for viewing and managing TCC (privacy) permissions.

Requires Full Disk Access for Terminal:
  System Settings → Privacy & Security → Full Disk Access → add Terminal
"""

import sqlite3
import subprocess
import shutil
import os
import sys
import tempfile
import json
import time
from pathlib import Path
from datetime import datetime
from typing import Optional
from dataclasses import dataclass, asdict

from textual.app import App, ComposeResult
from textual.widgets import (
    Header, Footer, DataTable, Input, Label, Static, Button, Rule
)
from textual.containers import Container, Horizontal, Vertical, ScrollableContainer
from textual.binding import Binding
from textual.reactive import reactive
from textual.screen import ModalScreen
from rich.text import Text
from rich.markup import escape


# ── TCC Database Paths ────────────────────────────────────────────────────────

USER_TCC_DB   = Path.home() / "Library/Application Support/com.apple.TCC/TCC.db"
SYSTEM_TCC_DB = Path("/Library/Application Support/com.apple.TCC/TCC.db")

# ── Cache ─────────────────────────────────────────────────────────────────────

CACHE_PATH = Path.home() / ".cache" / "reviewAppPerms" / "permissions_cache.json"
CACHE_TTL  = 300  # seconds (5 minutes)


# ── Service Definitions ───────────────────────────────────────────────────────

SERVICE_MAP: dict[str, tuple[str, str]] = {
    "kTCCServiceCalendar":                    ("Calendar",            "📅"),
    "kTCCServiceReminders":                   ("Reminders",           "✅"),
    "kTCCServiceContacts":                    ("Contacts",            "👤"),
    "kTCCServiceAddressBook":                 ("Contacts",            "👤"),
    "kTCCServicePhotos":                      ("Photos",              "🖼 "),
    "kTCCServiceCamera":                      ("Camera",              "📷"),
    "kTCCServiceMicrophone":                  ("Microphone",          "🎤"),
    "kTCCServiceScreenCapture":               ("Screen Recording",    "🖥 "),
    "kTCCServiceAccessibility":               ("Accessibility",       "♿"),
    "kTCCServiceFullDiskAccess":              ("Full Disk Access",    "💾"),
    "kTCCServiceSystemPolicyAllFiles":        ("All Files",           "📂"),
    "kTCCServiceSystemPolicySysAdminFiles":   ("Admin Files",         "🔐"),
    "kTCCServiceSystemPolicyDownloadsFolder": ("Downloads Folder",    "⬇ "),
    "kTCCServiceSystemPolicyDesktopFolder":   ("Desktop Folder",      "🗂 "),
    "kTCCServiceSystemPolicyDocumentsFolder": ("Documents Folder",    "📄"),
    "kTCCServiceSystemPolicyNetworkVolumes":  ("Network Volumes",     "🌐"),
    "kTCCServiceSystemPolicyRemovableVolumes":("Removable Volumes",   "💿"),
    "kTCCServiceBluetoothAlways":             ("Bluetooth",           "🔷"),
    "kTCCServiceSpeechRecognition":           ("Speech Recognition",  "🗣 "),
    "kTCCServiceListenEvent":                 ("Input Monitoring",    "⌨ "),
    "kTCCServicePostEvent":                   ("Automation",          "⚙ "),
    "kTCCServiceAppleEvents":                 ("Automation",          "⚙ "),
    "kTCCServiceDeveloperTool":               ("Developer Tools",     "🛠 "),
    "kTCCServiceFocus":                       ("Focus",               "🎯"),
    "kTCCServiceMediaLibrary":                ("Media & Apple Music", "🎵"),
    "kTCCServiceMotion":                      ("Motion & Fitness",    "🏃"),
    "kTCCServiceWillow":                      ("Home",                "🏠"),
    "kTCCServiceHealthShare":                 ("Health",              "❤ "),
    "kTCCServiceHealthUpdate":                ("Health Update",       "❤ "),
    "kTCCServiceLocalNetwork":                ("Local Network",       "📡"),
    "kTCCServiceUserTracking":                ("App Tracking",        "📍"),
    "kTCCServiceLiverpool":                   ("Location Services",   "📍"),
    "kTCCServiceUbiquity":                    ("iCloud",              "☁ "),
    "kTCCServiceSiri":                        ("Siri & Dictation",    "🎙 "),
    "kTCCServiceFileProviderPresence":        ("File Provider",       "📁"),
    "kTCCServiceGameCenterFriends":           ("Game Center",         "🎮"),
    "kTCCServiceScreenTimeWebContent":        ("Screen Time",         "⏱ "),
    "kTCCServiceExposureNotification":        ("Exposure Notification","🦠"),
}

# Maps TCC service key → tccutil service name
TCCUTIL_MAP: dict[str, str] = {
    "kTCCServiceCalendar":                    "Calendar",
    "kTCCServiceReminders":                   "Reminders",
    "kTCCServiceContacts":                    "Contacts",
    "kTCCServiceAddressBook":                 "AddressBook",
    "kTCCServicePhotos":                      "Photos",
    "kTCCServiceCamera":                      "Camera",
    "kTCCServiceMicrophone":                  "Microphone",
    "kTCCServiceScreenCapture":               "ScreenCapture",
    "kTCCServiceAccessibility":               "Accessibility",
    "kTCCServiceFullDiskAccess":              "SystemPolicyAllFiles",
    "kTCCServiceSystemPolicyAllFiles":        "SystemPolicyAllFiles",
    "kTCCServiceSystemPolicySysAdminFiles":   "SystemPolicySysAdminFiles",
    "kTCCServiceSystemPolicyDownloadsFolder": "SystemPolicyDownloadsFolder",
    "kTCCServiceSystemPolicyDesktopFolder":   "SystemPolicyDesktopFolder",
    "kTCCServiceSystemPolicyDocumentsFolder": "SystemPolicyDocumentsFolder",
    "kTCCServiceListenEvent":                 "ListenEvent",
    "kTCCServicePostEvent":                   "PostEvent",
    "kTCCServiceAppleEvents":                 "AppleEvents",
    "kTCCServiceDeveloperTool":               "DeveloperTool",
    "kTCCServiceMediaLibrary":                "MediaLibrary",
    "kTCCServiceLocalNetwork":                "LocalNetwork",
    "kTCCServiceSiri":                        "Siri",
    "kTCCServiceSpeechRecognition":           "SpeechRecognition",
    "kTCCServiceBluetoothAlways":             "BluetoothAlways",
    "kTCCServiceFocus":                       "FocusStatus",
    "kTCCServiceMotion":                      "Motion",
    "kTCCServiceUserTracking":                "UserTracking",
    "kTCCServiceScreenCapture":               "ScreenCapture",
}

# Maps TCC service key → System Settings privacy pane identifier
SETTINGS_PANE_MAP: dict[str, str] = {
    "kTCCServiceCalendar":                    "Privacy_Calendars",
    "kTCCServiceReminders":                   "Privacy_Reminders",
    "kTCCServiceContacts":                    "Privacy_Contacts",
    "kTCCServiceAddressBook":                 "Privacy_Contacts",
    "kTCCServicePhotos":                      "Privacy_Photos",
    "kTCCServiceCamera":                      "Privacy_Camera",
    "kTCCServiceMicrophone":                  "Privacy_Microphone",
    "kTCCServiceScreenCapture":               "Privacy_ScreenCapture",
    "kTCCServiceAccessibility":               "Privacy_Accessibility",
    "kTCCServiceFullDiskAccess":              "Privacy_AllFiles",
    "kTCCServiceSystemPolicyAllFiles":        "Privacy_AllFiles",
    "kTCCServiceBluetoothAlways":             "Privacy_Bluetooth",
    "kTCCServiceListenEvent":                 "Privacy_ListenEvent",
    "kTCCServiceDeveloperTool":               "Privacy_DeveloperTool",
    "kTCCServiceFocus":                       "Privacy_FocusStatus",
    "kTCCServiceMediaLibrary":                "Privacy_Media",
    "kTCCServiceLocalNetwork":                "Privacy_LocalNetwork",
    "kTCCServiceSiri":                        "Privacy_Siri",
    "kTCCServiceSpeechRecognition":           "Privacy_SpeechRecognition",
    "kTCCServiceUserTracking":                "Privacy_Tracking",
}


# ── Data Model ────────────────────────────────────────────────────────────────

@dataclass
class Permission:
    service_key:   str
    service_name:  str
    service_icon:  str
    bundle_id:     str
    app_name:      str
    app_path:      str
    auth_value:    int    # 0=deny  2=allow  3=limited
    auth_reason:   int
    last_modified: int    # unix timestamp
    source:        str    # "User" | "System"
    client_type:   int    # 0=bundle ID  1=absolute path

    @property
    def path_valid(self) -> bool:
        if self.client_type == 1:
            return os.path.exists(self.bundle_id)
        if self.app_path in ("Path not found", "", "Unknown"):
            return False
        return os.path.exists(self.app_path)

    @property
    def status_label(self) -> Text:
        if self.auth_value == 2:
            return Text("● Allowed", style="bold #56d364")
        if self.auth_value == 0:
            return Text("✕ Denied ", style="bold #f85149")
        if self.auth_value == 3:
            return Text("◐ Limited", style="bold #e3b341")
        return Text(f"? ({self.auth_value})", style="dim")

    @property
    def status_str(self) -> str:
        return {2: "Allowed", 0: "Denied", 3: "Limited"}.get(self.auth_value, f"Unknown ({self.auth_value})")

    @property
    def modified_str(self) -> str:
        try:
            return datetime.fromtimestamp(self.last_modified).strftime("%Y-%m-%d %H:%M")
        except Exception:
            return "—"

    @property
    def tccutil_service(self) -> Optional[str]:
        return TCCUTIL_MAP.get(self.service_key)

    @property
    def settings_url(self) -> Optional[str]:
        pane = SETTINGS_PANE_MAP.get(self.service_key)
        return f"x-apple.systempreferences:com.apple.preference.security?{pane}" if pane else None

    @property
    def row_key(self) -> str:
        return f"{self.source}:{self.bundle_id}:{self.service_key}"


# ── App Resolution ────────────────────────────────────────────────────────────

_app_cache: dict[str, tuple[str, str]] = {}


def _resolve_app_info(bundle_id: str, client_type: int) -> tuple[str, str]:
    if client_type == 1:
        return Path(bundle_id).stem, bundle_id

    try:
        result = subprocess.run(
            ["mdfind", f"kMDItemCFBundleIdentifier == '{bundle_id}'"],
            capture_output=True, text=True, timeout=5,
        )
        paths = [p for p in result.stdout.strip().splitlines() if p.endswith(".app")]
        if paths:
            chosen = next((p for p in paths if "/Applications/" in p), paths[0])
            return Path(chosen).stem, chosen
    except Exception:
        pass

    parts = bundle_id.split(".")
    name = parts[-1].replace("-", " ").title() if parts else bundle_id
    return name, "Path not found"


def resolve_app(bundle_id: str, client_type: int) -> tuple[str, str]:
    key = f"{client_type}:{bundle_id}"
    if key not in _app_cache:
        _app_cache[key] = _resolve_app_info(bundle_id, client_type)
    return _app_cache[key]


# ── TCC DB Reader ─────────────────────────────────────────────────────────────

def read_tcc_db(db_path: Path, source: str) -> tuple[list[Permission], Optional[str]]:
    if not db_path.exists():
        return [], None

    tmp_path = None
    try:
        fd, tmp_path = tempfile.mkstemp(suffix=".db")
        os.close(fd)
        shutil.copy2(str(db_path), tmp_path)

        conn = sqlite3.connect(f"file:{tmp_path}?mode=ro&immutable=1", uri=True)
        conn.row_factory = sqlite3.Row
        cur = conn.cursor()

        cur.execute("SELECT name FROM sqlite_master WHERE type='table' AND name='access'")
        if not cur.fetchone():
            conn.close()
            return [], None

        cur.execute(
            "SELECT service, client, client_type, auth_value, "
            "COALESCE(auth_reason, 0) AS auth_reason, "
            "COALESCE(last_modified, 0) AS last_modified "
            "FROM access"
        )
        rows = cur.fetchall()
        conn.close()

        perms = []
        for row in rows:
            service_key  = row["service"]
            bundle_id    = row["client"]
            client_type  = row["client_type"] or 0
            service_name, service_icon = SERVICE_MAP.get(
                service_key,
                (service_key.replace("kTCCService", ""), "🔒"),
            )
            app_name, app_path = resolve_app(bundle_id, client_type)

            perms.append(Permission(
                service_key=service_key,
                service_name=service_name,
                service_icon=service_icon,
                bundle_id=bundle_id,
                app_name=app_name,
                app_path=app_path,
                auth_value=row["auth_value"] or 0,
                auth_reason=row["auth_reason"],
                last_modified=row["last_modified"],
                source=source,
                client_type=client_type,
            ))
        return perms, None

    except PermissionError:
        return [], (
            f"Cannot read {source} TCC database — "
            "grant Full Disk Access to Terminal in System Settings → Privacy & Security"
        )
    except sqlite3.OperationalError as e:
        return [], f"{source} DB locked or unreadable: {e}"
    except Exception as e:
        return [], f"{source} DB error: {e}"
    finally:
        if tmp_path and os.path.exists(tmp_path):
            os.unlink(tmp_path)


def save_cache(perms: list[Permission], errors: list[str], fetched_at: float) -> None:
    try:
        CACHE_PATH.parent.mkdir(parents=True, exist_ok=True)
        data = {
            "fetched_at": fetched_at,
            "errors":     errors,
            "permissions": [asdict(p) for p in perms],
        }
        CACHE_PATH.write_text(json.dumps(data))
    except Exception:
        pass


def load_cache() -> tuple[list[Permission], list[str], float, bool]:
    """Returns (perms, errors, fetched_at, is_fresh). is_fresh=False means stale/missing."""
    try:
        if not CACHE_PATH.exists():
            return [], [], 0.0, False
        data = json.loads(CACHE_PATH.read_text())
        fetched_at = float(data.get("fetched_at", 0))
        if time.time() - fetched_at > CACHE_TTL:
            return [], [], fetched_at, False
        perms = [Permission(**p) for p in data["permissions"]]
        return perms, data.get("errors", []), fetched_at, True
    except Exception:
        return [], [], 0.0, False


def load_all_permissions(force: bool = False) -> tuple[list[Permission], list[str], float]:
    """Returns (perms, errors, fetched_at). Uses local cache if fresh (< 5 min)."""
    if not force:
        perms, errors, fetched_at, is_fresh = load_cache()
        if is_fresh:
            return perms, errors, fetched_at

    all_perms: list[Permission] = []
    errors: list[str] = []

    for db_path, label in [(USER_TCC_DB, "User"), (SYSTEM_TCC_DB, "System")]:
        perms, err = read_tcc_db(db_path, label)
        all_perms.extend(perms)
        if err:
            errors.append(err)

    # Deduplicate by row_key, keeping the most recently modified entry
    seen: dict[str, Permission] = {}
    for p in all_perms:
        existing = seen.get(p.row_key)
        if existing is None or p.last_modified > existing.last_modified:
            seen[p.row_key] = p
    all_perms = list(seen.values())

    all_perms.sort(key=lambda p: (p.app_name.lower(), p.service_name))

    fetched_at = time.time()
    save_cache(all_perms, errors, fetched_at)
    return all_perms, errors, fetched_at


# ── Confirm Dialog ────────────────────────────────────────────────────────────

CONFIRM_CSS = """
ConfirmScreen {
    align: center middle;
}
#dialog {
    width: 64;
    height: auto;
    background: #161b22;
    border: thick #f85149;
    padding: 1 3;
}
#dialog-title {
    text-align: center;
    text-style: bold;
    color: #f85149;
    padding: 0 0 1 0;
}
#dialog-message {
    color: #c9d1d9;
    padding: 0 0 1 0;
}
#dialog-buttons {
    height: 3;
    align: center middle;
}
#btn-confirm { margin: 0 1; }
#btn-cancel  { margin: 0 1; }
"""


class ConfirmScreen(ModalScreen):
    CSS = CONFIRM_CSS

    def __init__(self, title: str, message: str, confirm_label: str = "Yes, Revoke") -> None:
        super().__init__()
        self._title         = title
        self._message       = message
        self._confirm_label = confirm_label

    def compose(self) -> ComposeResult:
        with Container(id="dialog"):
            yield Label(self._title, id="dialog-title")
            yield Static(self._message, id="dialog-message")
            with Horizontal(id="dialog-buttons"):
                yield Button(self._confirm_label, id="btn-confirm", variant="error")
                yield Button("Cancel",            id="btn-cancel",  variant="default")

    def on_button_pressed(self, event: Button.Pressed) -> None:
        self.dismiss(event.button.id == "btn-confirm")


# ── Main App ──────────────────────────────────────────────────────────────────

APP_CSS = """
Screen {
    background: #0d1117;
    layers: base overlay;
}

/* ── header bar ── */
#header-bar {
    dock: top;
    height: 1;
    background: #1f6feb;
    color: #ffffff;
    text-align: center;
    text-style: bold;
    padding: 0 2;
    layer: base;
}

/* ── FDA warning ── */
#fda-warning {
    dock: top;
    height: auto;
    background: #b91c1c;
    color: #ffffff;
    padding: 0 2;
    layer: base;
}

/* ── filter bar ── */
#filter-bar {
    dock: top;
    height: 3;
    background: #161b22;
    padding: 0 1;
    border-bottom: solid #30363d;
    layer: base;
}

#filter-input {
    background: #0d1117;
    border: solid #30363d;
    color: #c9d1d9;
    height: 3;
}
#filter-input:focus {
    border: solid #1f6feb;
}

/* ── stats bar ── */
#stats-bar {
    dock: top;
    height: 1;
    background: #161b22;
    color: #8b949e;
    padding: 0 2;
    layer: base;
}

/* ── table ── */
#table-wrap {
    height: 1fr;
    margin: 0 1;
    border: solid #30363d;
}

DataTable {
    background: #0d1117;
    color: #c9d1d9;
}
DataTable > .datatable--header {
    background: #161b22;
    color: #58a6ff;
    text-style: bold;
}
DataTable > .datatable--cursor {
    background: #1f2733;
}
DataTable > .datatable--fixed {
    background: #161b22;
}
DataTable > .datatable--header-cursor {
    background: #1f6feb44;
}

/* ── detail panel ── */
#detail-panel {
    dock: bottom;
    height: 13;
    background: #161b22;
    border-top: solid #30363d;
    padding: 0 0 1 0;
    layer: base;
}
#detail-header {
    background: #1c2128;
    color: #58a6ff;
    text-style: bold;
    height: 1;
    padding: 0 2;
}
#detail-body {
    padding: 0 2;
    color: #c9d1d9;
    height: 11;
}

/* ── footer ── */
Footer {
    background: #161b22;
    color: #8b949e;
}
Footer > .footer--key {
    background: #30363d;
    color: #c9d1d9;
}
"""


class PermissionApp(App):
    CSS   = APP_CSS
    TITLE = "macOS Permission Manager"

    BINDINGS = [
        Binding("f",       "focus_filter",    "/ Filter",        show=True),
        Binding("escape",  "clear_filter",    "Clear",           show=False),
        Binding("m",       "filter_missing",      "Missing Paths",    show=True),
        Binding("x",       "delete_orphaned",     "Delete Orphaned",  show=True),
        Binding("ctrl+x",  "delete_all_orphaned", "Delete All Missing",show=True),
        Binding("r",       "revoke",              "Revoke",           show=True),
        Binding("o",       "open_settings",   "System Settings", show=True),
        Binding("d",       "toggle_detail",   "Toggle Details",  show=True),
        Binding("ctrl+r",  "reload",          "Reload",          show=True),
        Binding("q",       "quit",            "Quit",            show=True),
    ]

    filter_text  = reactive("", init=False)
    detail_shown = reactive(True)

    def __init__(self) -> None:
        super().__init__()
        self._all:        list[Permission] = []
        self._visible:    list[Permission] = []
        self._selected:   Optional[Permission] = None
        self._errors:     list[str] = []
        self._fetched_at: float = 0.0
        self._from_cache: bool = False

    # ── layout ──────────────────────────────────────────────────────────────

    def compose(self) -> ComposeResult:
        yield Static(
            "  🍎  macOS App Permission Manager",
            id="header-bar",
        )
        yield Static("", id="fda-warning")
        with Container(id="filter-bar"):
            yield Input(
                placeholder="🔍  Filter by app name, service, bundle ID, or status…",
                id="filter-input",
            )
        yield Static("", id="stats-bar")
        with Container(id="table-wrap"):
            yield DataTable(id="perm-table", cursor_type="row", zebra_stripes=True)
        with Container(id="detail-panel"):
            yield Static("  Select a row  ·  press ↑↓ to navigate", id="detail-header")
            yield Static("", id="detail-body")
        yield Footer()

    def on_mount(self) -> None:
        table = self.query_one("#perm-table", DataTable)
        table.add_columns("  App Name", "Service", "Status", "Bundle / Path", "Modified", "Src")
        self._do_load()

    # ── data ─────────────────────────────────────────────────────────────────

    def _do_load(self, force: bool = False) -> None:
        # Check whether the on-disk cache is still fresh before hitting TCC DBs
        _, _, cached_at, is_fresh = load_cache()
        if not force and is_fresh:
            self._from_cache = True
            self.notify("Using cached permissions (< 5 min old)", timeout=2)
        else:
            self._from_cache = False
            self.notify("Reading TCC databases…", timeout=2)

        self._all, self._errors, self._fetched_at = load_all_permissions(force=force)
        self._apply_filter()

        warning = self.query_one("#fda-warning", Static)
        if self._errors:
            warning.update("  ⚠  " + "   ·   ".join(self._errors))
            warning.display = True
        else:
            warning.display = False

    def _apply_filter(self) -> None:
        q = self.filter_text.lower().strip()
        show_invalid_only = q in ("missing", "invalid", "not found")
        self._visible = [
            p for p in self._all
            if not q
            or (show_invalid_only and not p.path_valid)
            or q in p.app_name.lower()
            or q in p.service_name.lower()
            or q in p.bundle_id.lower()
            or q in p.app_path.lower()
            or q in p.status_str.lower()
        ]
        self._refresh_table()

    def _refresh_table(self) -> None:
        table = self.query_one("#perm-table", DataTable)
        table.clear()

        for perm in self._visible:
            bundle_disp = perm.bundle_id
            if len(bundle_disp) > 44:
                bundle_disp = "…" + bundle_disp[-43:]

            app_disp = perm.app_name
            if len(app_disp) > 24:
                app_disp = app_disp[:23] + "…"

            src = Text(perm.source, style="#8b949e" if perm.source == "System" else "#58a6ff")

            if not perm.path_valid:
                app_cell = Text()
                app_cell.append(f"  {app_disp} ", style="#c9d1d9")
                app_cell.append("⚠", style="bold #e3b341")
            else:
                app_cell = Text(f"  {app_disp}", style="#c9d1d9")

            table.add_row(
                app_cell,
                f"{perm.service_icon} {perm.service_name}",
                perm.status_label,
                bundle_disp,
                perm.modified_str,
                src,
                key=perm.row_key,
            )

        # stats bar
        total   = len(self._all)
        showing = len(self._visible)
        allowed = sum(1 for p in self._visible if p.auth_value == 2)
        denied  = sum(1 for p in self._visible if p.auth_value == 0)
        limited = sum(1 for p in self._visible if p.auth_value == 3)
        invalid = sum(1 for p in self._all if not p.path_valid)

        label = f"  {showing}/{total} entries" if self.filter_text else f"  {total} total entries"

        if self._fetched_at:
            ts = datetime.fromtimestamp(self._fetched_at).strftime("%H:%M:%S")
            cache_tag = f"[dim]cached {ts}[/]" if self._from_cache else f"[dim]fetched {ts}[/]"
        else:
            cache_tag = ""

        invalid_tag = f"   ·   [#e3b341]⚠ {invalid} missing path[/]" if invalid else ""

        self.query_one("#stats-bar", Static).update(
            f"{label}   ·   "
            f"[#56d364]● {allowed} allowed[/]   "
            f"[#f85149]✕ {denied} denied[/]   "
            f"[#e3b341]◐ {limited} limited[/]"
            + invalid_tag
            + (f"   ·   {cache_tag}" if cache_tag else "")
        )

    # ── navigation / detail ───────────────────────────────────────────────────

    def _perm_for_key(self, key: str) -> Optional[Permission]:
        return next((p for p in self._visible if p.row_key == key), None)

    def _show_detail(self, perm: Permission) -> None:
        self._selected = perm

        if perm.auth_value == 2:
            status_markup = "[bold #56d364]● Allowed[/]"
        elif perm.auth_value == 0:
            status_markup = "[bold #f85149]✕ Denied[/]"
        elif perm.auth_value == 3:
            status_markup = "[bold #e3b341]◐ Limited[/]"
        else:
            status_markup = f"[dim]? ({perm.auth_value})[/]"

        self.query_one("#detail-header", Static).update(
            f"  {perm.service_icon}  {perm.app_name}  →  {perm.service_name}"
        )

        tcc_cmd = (
            f"tccutil reset {perm.tccutil_service} {perm.bundle_id}"
            if perm.tccutil_service
            else "not supported via tccutil"
        )

        if perm.path_valid:
            path_markup = f"[#c9d1d9]{escape(perm.app_path)}[/]"
        else:
            path_markup = f"[#f85149]{escape(perm.app_path)}[/]  [bold #e3b341]⚠ path not found — app may be uninstalled[/]"

        lines = [
            f"  [#8b949e]Status      [/]  {status_markup}",
            f"  [#8b949e]App Name    [/]  [#c9d1d9]{escape(perm.app_name)}[/]",
            f"  [#8b949e]Bundle ID   [/]  [#c9d1d9]{escape(perm.bundle_id)}[/]",
            f"  [#8b949e]App Path    [/]  {path_markup}",
            f"  [#8b949e]Service     [/]  [#c9d1d9]{perm.service_name}[/]  [dim]({perm.service_key})[/]",
            f"  [#8b949e]Last Set    [/]  [#c9d1d9]{perm.modified_str}[/]",
            f"  [#8b949e]Source      [/]  [#c9d1d9]{perm.source} TCC Database[/]",
            f"  [#8b949e]tccutil cmd [/]  [dim]{escape(tcc_cmd)}[/]",
        ]
        self.query_one("#detail-body", Static).update("\n".join(lines))

    def on_data_table_row_highlighted(self, event: DataTable.RowHighlighted) -> None:
        if event.row_key and (perm := self._perm_for_key(event.row_key.value or "")):
            self._show_detail(perm)

    def on_data_table_row_selected(self, event: DataTable.RowSelected) -> None:
        if event.row_key and (perm := self._perm_for_key(event.row_key.value or "")):
            self._show_detail(perm)

    # ── filter ────────────────────────────────────────────────────────────────

    def on_input_changed(self, event: Input.Changed) -> None:
        self.filter_text = event.value
        self._apply_filter()

    # ── actions ───────────────────────────────────────────────────────────────

    def action_focus_filter(self) -> None:
        self.query_one("#filter-input", Input).focus()

    def action_clear_filter(self) -> None:
        inp = self.query_one("#filter-input", Input)
        if inp.value:
            inp.value = ""
        else:
            self.query_one("#perm-table", DataTable).focus()

    def action_filter_missing(self) -> None:
        inp = self.query_one("#filter-input", Input)
        if inp.value == "missing":
            inp.value = ""
        else:
            inp.value = "missing"
            self.query_one("#perm-table", DataTable).focus()

    def action_delete_orphaned(self) -> None:
        if not self._selected:
            self.notify("Navigate to a row first", severity="warning")
            return
        perm = self._selected
        if perm.path_valid:
            self.notify("App path still exists — use r to Revoke instead", severity="warning")
            return
        if not perm.tccutil_service:
            self.notify(f"Cannot remove {escape(perm.service_name)} via tccutil", severity="warning")
            return

        def on_confirm(confirmed: bool) -> None:
            if confirmed:
                self._do_revoke(perm)

        self.push_screen(
            ConfirmScreen(
                "🗑  Delete Orphaned Permission",
                f"[bold #e3b341]⚠ App path not found — likely uninstalled[/]\n\n"
                f"Remove stale [bold]{escape(perm.service_name)}[/bold] entry for\n"
                f"[bold]{escape(perm.app_name)}[/bold]\n"
                f"[dim]{escape(perm.bundle_id)}[/dim]",
                confirm_label="Yes, Delete",
            ),
            on_confirm,
        )

    def action_delete_all_orphaned(self) -> None:
        stale = [p for p in self._all if not p.path_valid and p.tccutil_service]
        if not stale:
            self.notify("No orphaned permissions found", severity="information")
            return

        def on_confirm(confirmed: bool) -> None:
            if not confirmed:
                return
            failed = []
            for perm in stale:
                try:
                    result = subprocess.run(
                        ["tccutil", "reset", perm.tccutil_service, perm.bundle_id],
                        capture_output=True, text=True, timeout=10,
                    )
                    if result.returncode != 0:
                        failed.append(perm.app_name)
                except Exception:
                    failed.append(perm.app_name)
            if failed:
                self.notify(f"Failed to remove: {', '.join(failed)}", severity="error", timeout=6)
            else:
                self.notify(
                    f"✓ Removed {len(stale)} orphaned permission{'s' if len(stale) != 1 else ''}",
                    severity="information", timeout=4,
                )
            self.action_reload()

        skipped = [p for p in self._all if not p.path_valid and not p.tccutil_service]
        skip_note = (
            f"\n[dim]{len(skipped)} entries cannot be removed via tccutil and will be skipped.[/]"
            if skipped else ""
        )
        self.push_screen(
            ConfirmScreen(
                "🗑  Delete All Orphaned Permissions",
                f"[bold #e3b341]⚠ {len(stale)} permission{'s' if len(stale) != 1 else ''} found for apps with missing paths[/]\n\n"
                f"These apps appear to be uninstalled or moved.\n"
                f"All orphaned TCC entries will be removed."
                + skip_note,
                confirm_label=f"Yes, Delete All ({len(stale)})",
            ),
            on_confirm,
        )

    def action_reload(self) -> None:
        _app_cache.clear()
        self._do_load(force=True)
        self.notify("Permissions reloaded — cache updated")

    def action_toggle_detail(self) -> None:
        panel = self.query_one("#detail-panel")
        panel.display = not panel.display

    def action_revoke(self) -> None:
        if not self._selected:
            self.notify("Navigate to a row first", severity="warning")
            return
        perm = self._selected
        if not perm.tccutil_service:
            self.notify(f"Cannot revoke {perm.service_name} via tccutil", severity="warning")
            return

        def on_confirm(confirmed: bool) -> None:
            if confirmed:
                self._do_revoke(perm)

        self.push_screen(
            ConfirmScreen(
                "⚠  Revoke Permission",
                f"Remove [bold]{perm.service_name}[/bold] access from\n"
                f"[bold]{perm.app_name}[/bold]\n"
                f"[dim]{perm.bundle_id}[/dim]\n\n"
                "The app will need to request permission again next time it tries to use this service.",
            ),
            on_confirm,
        )

    def _do_revoke(self, perm: Permission) -> None:
        try:
            result = subprocess.run(
                ["tccutil", "reset", perm.tccutil_service, perm.bundle_id],
                capture_output=True, text=True, timeout=10,
            )
            if result.returncode == 0:
                self.notify(
                    f"✓ Revoked {perm.service_name} for {perm.app_name}",
                    severity="information",
                    timeout=4,
                )
                self.action_reload()
            else:
                err = (result.stderr or result.stdout).strip()
                self.notify(f"tccutil failed: {err or 'unknown error'}", severity="error")
        except Exception as e:
            self.notify(f"Error: {e}", severity="error")

    def action_open_settings(self) -> None:
        if not self._selected:
            self.notify("Navigate to a row first", severity="warning")
            return
        perm = self._selected
        url  = perm.settings_url or "x-apple.systempreferences:com.apple.preference.security"
        subprocess.run(["open", url])
        self.notify(f"Opened System Settings → {perm.service_name}")


# ── Entry Point ───────────────────────────────────────────────────────────────

if __name__ == "__main__":
    PermissionApp().run()
