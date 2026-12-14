#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

APP="Build/${APP_NAME:-SoftNotch}.app"
if [ ! -d "$APP" ]; then
  echo "✗ $APP not found. Run ./scripts/build.sh first." >&2
  exit 1
fi

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")
mkdir -p Dist
rm -f Dist/*.dmg Dist/*.zip Dist/SHA256SUMS.txt

ZIP_VERSIONED="Dist/SoftNotch-${VERSION}-AppleSilicon.zip"
ZIP_LATEST="Dist/SoftNotch.zip"
DMG_VERSIONED="Dist/SoftNotch-${VERSION}-AppleSilicon.dmg"
DMG_LATEST="Dist/SoftNotch.dmg"

ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP_VERSIONED"
cp "$ZIP_VERSIONED" "$ZIP_LATEST"

STAGING="$(mktemp -d)"
trap 'rm -rf "$STAGING"' EXIT
ditto "$APP" "$STAGING/SoftNotch.app"
ln -s /Applications "$STAGING/Applications"
hdiutil create -volname "SoftNotch" -srcfolder "$STAGING" -ov -format UDZO "$DMG_VERSIONED" >/dev/null
cp "$DMG_VERSIONED" "$DMG_LATEST"

(
  cd Dist
  shasum -a 256 SoftNotch-*.dmg SoftNotch-*.zip SoftNotch.dmg SoftNotch.zip > SHA256SUMS.txt
)

echo "✓ Packaged artifacts in Dist/:"
ls -lh Dist
