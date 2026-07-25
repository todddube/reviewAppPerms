# ReviewAppPerms — Open Recommendations

_Last updated: 2026-07-25 · Toolchain: macOS 26.6, Xcode 26.4, Swift 6.3._

**Status:** `swift build` ✅ · `swift test` 86/86 ✅ · `xcodebuild … BUILD SUCCEEDED` ✅ (asset catalog / app icon compiles).

All previously identified review findings (configuration drift, WAL sidecar copy, cross-DB dedup, toast race, `mdfind` escaping, temp/cache file hardening, `isPathValid`/`stats` caching, `@Observable` migration, concurrency annotations, deprecated API, sort consolidation, logging, docs, and the missing app icon) have been implemented and verified. See git history for the specifics.

The only item deliberately left open:

---

## Developer ID signing + notarization _(release-time, not a code change)_

The Xcode project currently signs ad-hoc (`CODE_SIGN_IDENTITY = "-"`). Hardened Runtime is on and there is correctly no App Sandbox (incompatible with reading the TCC databases) — but an ad-hoc-signed app that requests Full Disk Access is high-friction for end users (Gatekeeper warnings) and cannot be notarized.

**When preparing a distributable build:**
1. Sign with a **Developer ID Application** certificate (set `DEVELOPMENT_TEAM` / `CODE_SIGN_IDENTITY` in the target, or archive via Xcode's Organizer).
2. Notarize with `xcrun notarytool submit … --wait`, then `xcrun stapler staple` the `.app`.
3. Verify with `spctl -a -vvv --type exec ReviewAppPerms.app` and `codesign --verify --deep --strict`.

This requires an Apple Developer account + signing certificate, so it belongs to the release process rather than the source tree. No code change is needed until then.
