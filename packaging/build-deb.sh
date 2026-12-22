#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

VERSION="$(sed -n 's/^version:[[:space:]]*\([^+[:space:]]*\).*/\1/p' pubspec.yaml | head -n1)"
if [[ -z "$VERSION" ]]; then
  echo "Could not read version from pubspec.yaml" >&2
  exit 1
fi

BUNDLE_DIR="$ROOT/build/linux/x64/release/bundle"
if [[ "${SKIP_BUILD:-0}" != "1" ]]; then
  flutter build linux --release
fi

if [[ ! -x "$BUNDLE_DIR/bloatguard" ]]; then
  echo "Missing Linux release bundle at $BUNDLE_DIR" >&2
  exit 1
fi

PKG_ROOT="$ROOT/build/deb/bloatguard_${VERSION}_amd64"
rm -rf "$PKG_ROOT"
mkdir -p \
  "$PKG_ROOT/DEBIAN" \
  "$PKG_ROOT/opt/bloatguard" \
  "$PKG_ROOT/usr/bin" \
  "$PKG_ROOT/usr/share/applications" \
  "$PKG_ROOT/usr/share/metainfo" \
  "$PKG_ROOT/usr/share/icons/hicolor/192x192/apps"

cp -a "$BUNDLE_DIR/." "$PKG_ROOT/opt/bloatguard/"
cat > "$PKG_ROOT/usr/bin/bloatguard" <<'EOF'
#!/bin/sh
exec /opt/bloatguard/bloatguard "$@"
EOF
chmod 0755 "$PKG_ROOT/usr/bin/bloatguard"

install -m 0644 \
  "$ROOT/packaging/linux/io.github.revdfdev.bloatguard.desktop" \
  "$PKG_ROOT/usr/share/applications/io.github.revdfdev.bloatguard.desktop"
install -m 0644 \
  "$ROOT/packaging/linux/io.github.revdfdev.bloatguard.metainfo.xml" \
  "$PKG_ROOT/usr/share/metainfo/io.github.revdfdev.bloatguard.metainfo.xml"
install -m 0644 \
  "$ROOT/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png" \
  "$PKG_ROOT/usr/share/icons/hicolor/192x192/apps/io.github.revdfdev.bloatguard.png"

INSTALLED_KB="$(du -sk "$PKG_ROOT/opt" "$PKG_ROOT/usr" | awk '{s+=$1} END {print s}')"

cat > "$PKG_ROOT/DEBIAN/control" <<EOF
Package: bloatguard
Version: $VERSION
Section: utils
Priority: optional
Architecture: amd64
Installed-Size: $INSTALLED_KB
Depends: adb | android-tools-adb, libgtk-3-0t64 | libgtk-3-0, libsecret-1-0
Maintainer: revdfdev <mkodekar@zoho.com>
Homepage: https://github.com/revdfdev/bloatguard
Description: Safe Android debloater with OTA snapshots and UAD-ng sync
 Cross-platform no-root Android debloater over ADB (desktop) and Shizuku
 (Android) with post-action verification, scan-completeness guards,
 JSON snapshots for OTA re-apply/rollback, and FOSS replacement suggestions.
EOF

mkdir -p "$ROOT/dist"
OUT_DEB="$ROOT/dist/bloatguard_${VERSION}_amd64.deb"
dpkg-deb --build --root-owner-group "$PKG_ROOT" "$OUT_DEB"
echo "Built $OUT_DEB"
