# Changelog

## Unreleased (v1.1.0)

### Safety & Reliability
- **Scan completeness tracking:** Required `pm list packages` queries (`-e`, `-d`, `-3`, `-u`, and `-s` when enabled) are now tracked as `Complete`, `Partial`, or `Failed`. Failed queries are no longer treated as empty sets; partial scans show which query failed and lock the UI into read-only mode.
- **Post-action state verification:** After every `disable`, `uninstall`, or `restore` command exits `0`, BloatGuard re-queries the exact `package:<name>` line and raises an error if the device state did not actually change.
- **Full bulk confirmation review:** Replaced the 8-item truncation with a full scrollable package list showing system vs user counts, safety level breakdown, separate Disable vs Uninstall consequence descriptions, and an explicit acknowledgment checkbox before bulk uninstall.
- **Unsafe guard enforced everywhere:** `_executeBatch()` now blocks `SafetyLevel.unsafe` packages for all non-restore actions, including imported snapshots.
- **Explicit `--user <id>` support:** Added `AndroidUser` and `fetchAndroidUsers()` (`pm list users`) and passed `--user <id>` consistently across package queries, actions, and verification (repository layer ready for multi-user UI).

### New Features
- **Package snapshots & OTA diff:** Export deterministic, validated JSON snapshots of disabled and uninstalled system package states (`userId`, device model, Android version, timestamp). Import via paste/clipboard to preview the exact diff (`Disable`, `Uninstall`, `Restore`, missing on device, user ID mismatch) and apply actions through the confirmation dialog.
- **On-demand UAD-ng catalog sync:** Sync upstream `uad_lists.json` directly from **Settings → Catalog → Sync UAD-ng package list**, keeping original bundled names, FOSS alternatives, and offline fallback intact across repeated syncs.
- **Catalog provenance model:** Added optional `source`, `sourceVersion`, `confidence` (`Verified`, `Conditional`, `Unverified`), `androidVersions`, `testedDevices`, and `dependencies` fields plus a full schema/uniqueness validation test over `assets/bloat_catalog.json`.

### UI & UX Polish
- Replaced the launcher icon with a minimal adaptive shield icon (radial charcoal background, muted teal gradient, rounded check, `<monochrome>` layer for themed icons, and regenerated mipmap PNGs).
- Separated `All` / `System` / `User` into a Material 3 `SegmentedButton`, compacted safety filter chips, and moved bulk selection actions (`Select Low Risk`, `Select Visible`, `Clear`) to their own row.
- Updated safety labels to honest risk-based names (`Low Risk (UAD)`, `Optional`, `Caution`, `Unsafe`) with matching compact badge labels.
- Fixed Recover tab filter chip counts to reflect the active tab instead of Apps-tab counts, and added `Disabled` / `Uninstalled` / `User` pills across list rows and the detail sheet.
- Added subtle error tinting on Uninstall buttons, `"Scanning packages…"` status text during initial scan, bottom `viewPadding` clearance on bottom sheets, tooltip on the FOSS alternative icon, and plain-word Settings toggle subtitles.

### Tests
- Expanded automated test suite from 4 to 45 tests covering scan completeness, bulk confirm dialog, post-action verification, multi-user command construction, catalog schema validation, UAD-ng sync, snapshots, and UX audit fixes.

## v1.0.0 - 2026-12-07

- Initial cross-platform release for **Android (Shizuku)** and **Desktop (Linux, Windows, macOS via ADB)**.
- Added 5,411-package catalog merging Universal Android Debloater (UAD-ng) with curated **FOSS / F-Droid / ShizuStore** alternative recommendations.
- Added safety flags (`Recommended`, `Safe to Remove`, `Caution`, `Not Safe to Remove`) with protection for critical system packages.
- Added unified **Apps** tab (`All Apps`, `System & OEM`, `User`) and **Recover** tab (`pm enable` / `cmd package install-existing`).
- Added multi-action selection bar (`Disable`, `Uninstall`, `Recover`), tap-for-details sheet/pane, and real Android app icons on both mobile and desktop ADB.
- Added `Shizuku.bindUserService` (`IShellService.aidl`) with support for custom-named Shizuku forks (`Shizuku-Next`).
- Added **Theme Studio** (26 curated themes + 5-colour custom theme editor) and encrypted persistence via `flutter_secure_storage`.
