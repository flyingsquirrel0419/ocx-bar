#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 || $# -gt 2 ]]; then
  echo "usage: $0 <universal-binary> [output-directory]" >&2
  exit 2
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BINARY="$1"
OUTPUT_DIR="${2:-$ROOT_DIR/dist/release}"
DMG_PATH="$OUTPUT_DIR/OCX-Bar-universal.dmg"
WORK_DIR="$(mktemp -d /tmp/ocxbar-package.XXXXXX)"
APP_BUNDLE="$WORK_DIR/OCX Bar.app"
DMG_TEMP="$WORK_DIR/OCX-Bar-universal.dmg"
STAGING="$WORK_DIR/dmg-root"
trap 'rm -rf "$WORK_DIR"' EXIT

mkdir -p "$OUTPUT_DIR"
"$ROOT_DIR/script/stage_app.sh" "$BINARY" "$APP_BUNDLE"

if [[ -n "${SIGNING_IDENTITY:-}" ]]; then
  codesign --force --options runtime --timestamp --sign "$SIGNING_IDENTITY" "$APP_BUNDLE"
else
  codesign --force --sign - "$APP_BUNDLE"
fi

rm -rf "$STAGING" "$DMG_TEMP"
mkdir -p "$STAGING"
cp -RX "$APP_BUNDLE" "$STAGING/"
ln -s /Applications "$STAGING/Applications"
hdiutil create -volname "OCX Bar" -srcfolder "$STAGING" -ov -format UDZO "$DMG_TEMP"
rm -rf "$STAGING"

codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

if [[ -n "${APPLE_ID:-}" && -n "${APPLE_TEAM_ID:-}" && -n "${APPLE_APP_PASSWORD:-}" ]]; then
  xcrun notarytool submit "$DMG_TEMP" --apple-id "$APPLE_ID" --team-id "$APPLE_TEAM_ID" --password "$APPLE_APP_PASSWORD" --wait
  xcrun stapler staple "$APP_BUNDLE"
  xcrun stapler staple "$DMG_TEMP"
fi

cp -X "$DMG_TEMP" "$DMG_PATH"
echo "$DMG_PATH"
