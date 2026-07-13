#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "usage: $0 <OCXBar-binary> <OCXBar.app>" >&2
  exit 2
fi

BINARY="$1"
APP_BUNDLE="$2"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_MACOS"
cp -X "$BINARY" "$APP_MACOS/OCXBar"
chmod +x "$APP_MACOS/OCXBar"

cat >"$APP_CONTENTS/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>ko</string>
  <key>CFBundleExecutable</key><string>OCXBar</string>
  <key>CFBundleIdentifier</key><string>io.github.flyingsquirrel0419.OCXBar</string>
  <key>CFBundleName</key><string>OCX Bar</string>
  <key>CFBundleDisplayName</key><string>OCX Bar</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST

plutil -lint "$APP_CONTENTS/Info.plist" >/dev/null
xattr -cr "$APP_BUNDLE"
