#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

ARCH="$(uname -m)"
if [[ "$ARCH" != "arm64" ]]; then
  echo "Dock Mini supports Apple Silicon only. Current host architecture: $ARCH" >&2
  exit 1
fi

./scripts/package-app.sh

APP="$ROOT/dist/Dock Mini.app"
DMG="$ROOT/dist/DockMini.dmg"
CHECKSUM="$DMG.sha256"
STAGING="$(mktemp -d "${TMPDIR:-/tmp}/dockmini-dmg.XXXXXX")"
trap 'rm -rf "$STAGING"' EXIT

rm -f "$DMG" "$CHECKSUM"
mkdir -p "$STAGING"
cp -R "$APP" "$STAGING/Dock Mini.app"
ln -s /Applications "$STAGING/Applications"

hdiutil create \
  -volname "Dock Mini" \
  -srcfolder "$STAGING" \
  -ov \
  -format UDZO \
  "$DMG" >/dev/null
(cd "$(dirname "$DMG")" && shasum -a 256 "$(basename "$DMG")" > "$(basename "$CHECKSUM")")

echo "Created: $DMG"
echo "Checksum: $CHECKSUM"
