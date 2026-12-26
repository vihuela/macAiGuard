#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
MODE="install"
UNIVERSAL=0

for arg in "$@"; do
  case "$arg" in
    --local) MODE="local" ;;
    --universal) UNIVERSAL=1 ;;
  esac
done

if [ "$MODE" = "local" ]; then
  APP="$ROOT/AIHydraGuard.app"
else
  APP="/Applications/AIHydraGuard.app"
  pkill -x AIHydraGuard 2>/dev/null || true
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleDisplayName</key>
  <string>AI Hydra Guard</string>
  <key>CFBundleExecutable</key>
  <string>AIHydraGuard</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>com.matcha404.ai-hydra-guard</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>AI Hydra Guard</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>2.7.0</string>
  <key>CFBundleVersion</key>
  <string>17</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
PLIST

if [ -f "$ROOT/assets/AppIcon.icns" ]; then
  cp "$ROOT/assets/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

SOURCES=(
  "$ROOT/Sources/Models.swift"
  "$ROOT/Sources/PlainCopy.swift"
  "$ROOT/Sources/SystemEngine.swift"
  "$ROOT/Sources/AppState.swift"
  "$ROOT/Sources/RoutingPanelView.swift"
  "$ROOT/Sources/ContentView.swift"
  "$ROOT/Sources/AIHydraGuardApp.swift"
)

if [ "$UNIVERSAL" -eq 1 ]; then
  TMPDIR_BUILD="$(mktemp -d)"
  trap 'rm -rf "$TMPDIR_BUILD"' EXIT
  echo "==> Compiling Universal Binary (arm64 + x86_64)..."
  swiftc -O -parse-as-library -target arm64-apple-macos13.0 "${SOURCES[@]}" \
    -framework SwiftUI -framework AppKit -framework Foundation \
    -o "$TMPDIR_BUILD/AIHydraGuard-arm64"
  swiftc -O -parse-as-library -target x86_64-apple-macos13.0 "${SOURCES[@]}" \
    -framework SwiftUI -framework AppKit -framework Foundation \
    -o "$TMPDIR_BUILD/AIHydraGuard-x86_64"
  lipo -create -output "$APP/Contents/MacOS/AIHydraGuard" \
    "$TMPDIR_BUILD/AIHydraGuard-arm64" "$TMPDIR_BUILD/AIHydraGuard-x86_64"
  lipo -info "$APP/Contents/MacOS/AIHydraGuard"
else
  ARCH="$(uname -m)"
  TARGET="${ARCH}-apple-macos13.0"
  echo "==> Compiling AI Hydra Guard ($TARGET)..."
  swiftc -O -parse-as-library -target "$TARGET" "${SOURCES[@]}" \
    -framework SwiftUI -framework AppKit -framework Foundation \
    -o "$APP/Contents/MacOS/AIHydraGuard"
fi

xattr -cr "$APP"
codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"

echo "==> Build succeeded: $APP"
