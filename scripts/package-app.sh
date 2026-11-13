#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

ARCH="$(uname -m)"
if [[ "$ARCH" != "arm64" ]]; then
  echo "Dock Mini supports Apple Silicon only. Current host architecture: $ARCH" >&2
  exit 1
fi

swift build -c release --arch arm64
BIN_DIR="$(swift build -c release --arch arm64 --show-bin-path)"
BIN="$BIN_DIR/DockMini"
APP="$ROOT/dist/Dock Mini.app"
CONTENTS="$APP/Contents"

rm -rf "$APP"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"
mkdir -p "$CONTENTS/Resources/MenuBar"
cp "$BIN" "$CONTENTS/MacOS/DockMini"
cp "$ROOT/DockMini/Resources/Info.plist" "$CONTENTS/Info.plist"
cp "$ROOT/DockMini/Resources/DockMini.icns" "$CONTENTS/Resources/DockMini.icns"
cp "$ROOT/DockMini/Resources/MenuBar/DockMini-Template@2x.png" "$CONTENTS/Resources/MenuBar/DockMini-Template@2x.png"
mkdir -p "$CONTENTS/Resources/Settings"
cp "$ROOT/DockMini/Resources/SettingsFooter.html" "$CONTENTS/Resources/Settings/SettingsFooter.html"
chmod +x "$CONTENTS/MacOS/DockMini"

if [[ -n "${CODE_SIGN_IDENTITY:-}" ]]; then
  SIGNING_IDENTITY="$CODE_SIGN_IDENTITY"
else
  DEFAULT_LOCAL_SIGNING_IDENTITY="Dock Mini Local Signing"
  if security find-identity -v -p codesigning 2>/dev/null \
    | grep -Fq "\"$DEFAULT_LOCAL_SIGNING_IDENTITY\""; then
    SIGNING_IDENTITY="$DEFAULT_LOCAL_SIGNING_IDENTITY"
  else
    SIGNING_IDENTITY="-"
  fi
fi

BUNDLE_IDENTIFIER="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$CONTENTS/Info.plist")"
codesign --force --sign "$SIGNING_IDENTITY" --identifier "$BUNDLE_IDENTIFIER" --timestamp=none "$APP"
codesign --verify --deep --strict "$APP"

echo "Created: $APP"
if [[ "$SIGNING_IDENTITY" == "-" ]]; then
  echo "Ad-hoc signed development bundle. No matching local identity was found; set CODE_SIGN_IDENTITY to use another identity."
else
  echo "Signed with: $SIGNING_IDENTITY. Notarization remains a separate release step."
fi
