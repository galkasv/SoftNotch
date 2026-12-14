#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

APP="Build/${APP_NAME:-SoftNotch}.app"
BIN="$APP/Contents/MacOS/SoftNotch"

echo "→ Building SoftNotch (release)…"
swift build -c release --arch arm64

BUILT_BIN="$(swift build -c release --arch arm64 --show-bin-path)/SoftNotch"
if [ ! -f "$BUILT_BIN" ]; then
  echo "✗ Binary not found at $BUILT_BIN" >&2
  exit 1
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BUILT_BIN" "$BIN"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>SoftNotch</string>
  <key>CFBundleDisplayName</key><string>SoftNotch</string>
  <key>CFBundleExecutable</key><string>SoftNotch</string>
  <key>CFBundleIdentifier</key><string>com.softnotch.app</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0.0</string>
  <key>CFBundleVersion</key><string>100</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>CFBundleIconFile</key><string>AppIcon.icns</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key><array><string>en</string><string>uk</string></array>
  <key>LSUIElement</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>SoftNotch displays media playback metadata and controls active media players.</string>
  <key>NSCalendarsUsageDescription</key><string>SoftNotch displays your next upcoming calendar event inside the notch.</string>
  <key>NSCalendarsFullAccessUsageDescription</key><string>SoftNotch displays your next upcoming calendar event inside the notch.</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSSupportsAutomaticTermination</key><false/>
  <key>NSSupportsSuddenTermination</key><false/>
</dict>
</plist>
PLIST

# Compile vendored mediaremote-adapter (BSD-3-Clause)
MRA_SRC="Vendor/mediaremote-adapter"
if [ -d "$MRA_SRC" ]; then
  FW="$APP/Contents/Resources/mediaremote/MediaRemoteAdapter.framework"
  mkdir -p "$FW/Versions/A/Resources"
  clang -arch arm64 -mmacosx-version-min=14.0 -dynamiclib -O2 -fobjc-arc -fvisibility=default \
    -I"$MRA_SRC/include" -I"$MRA_SRC/src" \
    "$MRA_SRC"/src/adapter/*.m "$MRA_SRC/src/private/MediaRemote.m" "$MRA_SRC"/src/utility/*.m \
    -framework Foundation -framework AppKit -framework UniformTypeIdentifiers \
    -install_name @rpath/MediaRemoteAdapter.framework/Versions/A/MediaRemoteAdapter \
    -o "$FW/Versions/A/MediaRemoteAdapter"
  ln -sfn A "$FW/Versions/Current"
  ln -sfn Versions/Current/MediaRemoteAdapter "$FW/MediaRemoteAdapter"
  ln -sfn Versions/Current/Resources "$FW/Resources"
  cat > "$FW/Versions/A/Resources/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>MediaRemoteAdapter</string>
<key>CFBundleIdentifier</key><string>com.vandenbe.MediaRemoteAdapter</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleVersion</key><string>45</string>
</dict></plist>
PLIST
  cp "$MRA_SRC/bin/mediaremote-adapter.pl" "$APP/Contents/Resources/mediaremote/"
  cp "$MRA_SRC/LICENSE" "$APP/Contents/Resources/mediaremote/LICENSE-mediaremote-adapter.txt"
  codesign --force --sign - --timestamp=none "$FW"
fi

if [ -f "Assets/AppIcon.icns" ]; then
  cp "Assets/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

if [ -z "${SIGN_IDENTITY+set}" ]; then
  SIGN_IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null \
    | sed -n 's/.*"\(SoftNotch Self-Signed\)".*/\1/p' | head -1 || true)
fi

if [ -n "${SIGN_IDENTITY:-}" ] && [ "${SIGN_IDENTITY}" != "-" ]; then
  codesign --force --deep --sign "$SIGN_IDENTITY" --timestamp=none "$APP"
else
  codesign --force --deep --sign - --timestamp=none "$APP"
  echo "ℹ Signed ad-hoc. Run ./scripts/setup-signing.sh once for stable local permissions across rebuilds."
fi

codesign --verify --deep --strict "$APP"
echo "✓ BUILD OK: $APP"
