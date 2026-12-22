# BloatGuard

**Debloat once. Survive every OTA update. Roll back anything — on your phone or your laptop.**

BloatGuard is the open-source, no-root Android debloater built for people who want **verified safety**, **reversible changes**, and **one consistent workflow** across **Android (Shizuku)** and **Desktop (Linux, Windows, macOS via ADB)**.

---

## Install

### Android
- **[GitHub Releases](https://github.com/revdfdev/bloatguard/releases/latest)**: signed `bloatguard-1.1.0-release.apk`
- **ShizuStore**: PR open ([awesome-shizuku#228](https://github.com/timschneeb/awesome-shizuku/pull/228))
- **F-Droid / IzzyOnDroid**: metadata included in `release/`

Signing certificate SHA-256, to verify the APK you install:
`39:D5:33:D4:93:1A:0E:B4:34:4E:DE:B5:F9:08:82:B4:A0:9E:93:3F:E9:74:A3:60:D4:AC:AC:D8:FB:C5:09:86`

### Linux (Debian / Ubuntu / Mint / Pop!_OS)
- **Direct `.deb` download:** grab `bloatguard_1.1.0_amd64.deb` from **[GitHub Releases](https://github.com/revdfdev/bloatguard/releases/latest)** and install (pulls in `adb` automatically):
  ```sh
  sudo apt install ./bloatguard_1.1.0_amd64.deb
  ```
- **APT repository (signed, GitHub Pages):**
  ```sh
  curl -fsSL https://revdfdev.github.io/bloatguard/bloatguard-archive.gpg | sudo tee /etc/apt/keyrings/bloatguard.asc > /dev/null
  echo "deb [signed-by=/etc/apt/keyrings/bloatguard.asc] https://revdfdev.github.io/bloatguard stable main" | sudo tee /etc/apt/sources.list.d/bloatguard.list
  sudo apt update && sudo apt install bloatguard
  ```
- **Tarball:** `bloatguard-linux-x64.tar.gz` from GitHub Releases.
- **Packaging templates:** `.desktop`, AppStream `.metainfo.xml`, Flatpak manifest (Flathub / GNOME Software / KDE Discover), and Pacstall pacscript live under [`packaging/`](packaging/).

## Screenshots
<p>
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/1-apps.png" width="160" alt="Apps tab with User badges and tinted Uninstall actions" />
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/2-details.png" width="160" alt="Package details and FOSS alternative" />
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/6-snapshots.png" width="160" alt="Snapshots export and diff sheet over Recover tab" />
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/3-recover.png" width="160" alt="Recover disabled and uninstalled apps" />
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/4-settings.png" width="160" alt="Settings with UAD-ng sync and Shizuku status" />
  <img src="fastlane/metadata/android/en-US/images/phoneScreenshots/5-themes.png" width="160" alt="Theme Studio" />
</p>

## Why people switch to BloatGuard

| Feature | BloatGuard | Canta | UAD-ng (CLI/GUI) |
| --- | :---: | :---: | :---: |
| Android on-device (Shizuku) | Yes | Yes | No |
| Desktop (Linux / Windows / macOS ADB) | Yes | No | Yes |
| Snapshot JSON export, diff & re-apply after OTA | Yes | No | Partial |
| Post-action state verification | Yes | No | No |
| Scan completeness guard (read-only on partial scan) | Yes | No | No |
| Disable-first default + bulk uninstall checkbox gate | Yes | No | Optional |
| Live upstream UAD-ng sync | Yes | Yes | Built-in |
| Curated FOSS replacement suggestions | Yes | No | No |

### Built for safety you can verify
- **Survives OTA updates:** Save a deterministic JSON snapshot of your disabled and removed package states. When an update re-enables bloat, paste your snapshot, inspect the exact diff (`Disable`, `Uninstall`, `Restore`, missing on build), and re-apply only what changed.
- **Verified actions, not blind hope:** After every `pm` / `cmd package` command exits 0, BloatGuard re-queries the exact package state on your device and flags any silent OEM failure.
- **Honest scan status:** If any required `pm list packages` query fails, BloatGuard marks the scan **Partial** or **Failed**, names the failing query, and locks the UI into read-only mode instead of guessing package state.
- **No blind bulk wipes:** Reviewing a batch shows the full scrollable package list, system vs user counts, safety breakdown, and requires an explicit acknowledgment checkbox before bulk uninstall.
- **Protected system packages stay protected:** `Unsafe` packages are blocked across single actions, bulk selection, and imported snapshot apply.
- **Clear visual distinction:** Disable (pause, keeps data) uses calm cyan controls; Uninstall (trash) uses red tinting and labels `User` apps clearly. The **Recover** tab shows tab-accurate counts and distinguishes `Disabled` vs `Uninstalled` packages.
- **Fresh upstream data + offline fallback:** Pull the latest **UAD-ng** `uad_lists.json` directly from Settings (while keeping bundled names, FOSS alternatives, and `assets/bloat_catalog.json` as an offline fallback). Confidence badges (`Verified`, `Conditional`, `Unverified`) keep uncertain descriptions honest.
- **Explicit multi-user foundation:** Package commands support explicit `--user <id>` and `pm list users` discovery for work profiles and secondary users. *(UI profile switcher coming in a future update.)*
- **Polished, customizable UI:** New minimal adaptive shield launcher icon (with `<monochrome>` layer for Android 13+ themed icons), 26 curated themes, and a 5-colour custom theme editor.

---

## Quick Start

### On Android (No Root Required)
1. Install and start **Shizuku** (or a compatible fork such as Shizuku-Next) via Wireless Debugging or root.
2. Open **BloatGuard** and grant Shizuku permission when prompted (or from **Settings → Shizuku**).
3. *(Optional)* Open **Settings → Catalog → Sync UAD-ng package list** to pull the latest upstream definitions.

### On Desktop (Linux / Windows / macOS)
1. Enable **USB Debugging** on your phone and connect via USB (or wireless ADB).
2. Make sure `adb` (Android Platform Tools) is in your `PATH`.
3. Launch **BloatGuard**. *(Installing the BloatGuard APK on your phone also lets Desktop ADB stream real app icons.)*

---

## Changelog
See [CHANGELOG.md](CHANGELOG.md).

## Permissions (Android)
- `moe.shizuku.manager.permission.API_V23`: Runs `pm` and `dumpsys` commands through Shizuku without root.
- `android.permission.QUERY_ALL_PACKAGES`: Lists installed/disabled apps and loads app names and icons.
- `android.permission.INTERNET`: Used **only** when you manually tap **Sync UAD-ng package list** in Settings.
- `android.permission.DUMP` (provider-level): Restricts `IconProvider` (`io.github.revdfdev.bloatguard.icons`) to ADB shell (`uid 2000`) and system.

## Privacy & Trackers
Zero analytics. Zero ads. Zero crash-reporting SDKs. Zero background network calls. Network access occurs only when you manually tap **Sync UAD-ng package list** (HTTPS fetch of `uad_lists.json` from GitHub). All preferences stay encrypted on-device via `flutter_secure_storage`.

## Roadmap (v1.2+)
- **Direct Shizuku binder fast path (Android):** add an optional typed Kotlin path using `ShizukuBinderWrapper` + `IPackageManager` for faster scans and typed return codes, while keeping `AdbDeviceProvider` on `pm` for Desktop.
- **Multi-user / work profile picker UI:** expose `fetchAndroidUsers()` and `--user <id>` switching directly in the Home/Settings UI.
- **Persistent offline UAD-ng cache:** save synced `uad_lists.json` to disk across app restarts.
- **Native snapshot file import/export:** save and open `.json` snapshot files alongside clipboard copy/paste.

## Building from Source
- Flutter `3.50.1` (stable) + Android SDK
- Run tests: `flutter test`
- Build release APK: `flutter build apk --release` (`dependenciesInfo` disabled for F-Droid/IzzyOnDroid verification)
- Build and sign release APK: `python3 release.py` (see [RELEASING.md](RELEASING.md))

## License
Licensed under **GPL-3.0-or-later**. See [LICENSE](LICENSE).
