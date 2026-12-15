#!/bin/bash
# Builds dist/Noda.app (Apple Silicon, macOS 26+)
# Signing: auto-detects Developer ID Application certificate when available, falls back to ad-hoc (-).
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${VERSION:-0.1.0}"

mkdir -p Resources
if [ ! -f Resources/AppIcon.icns ]; then
  swift scripts/make-icon.swift Resources/AppIcon.iconset
  iconutil -c icns Resources/AppIcon.iconset -o Resources/AppIcon.icns
  rm -rf Resources/AppIcon.iconset
fi

swift build -c release --arch arm64
BIN_DIR="$(swift build -c release --arch arm64 --show-bin-path)"
BIN="$BIN_DIR/Noda"
CLI_BIN="$BIN_DIR/NodaCLI"
APP="$PWD/dist/Noda.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Helpers" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Noda"
if [ -f "$CLI_BIN" ]; then
  cp "$CLI_BIN" "$APP/Contents/Helpers/noda"
  chmod +x "$APP/Contents/Helpers/noda"
fi
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

# 复制全部多语言 .lproj（Spotlight 聚焦搜索与 macOS 系统菜单自动适配 8 种主流语言）
cp -R Resources/*.lproj "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Noda</string>
<key>CFBundleIdentifier</key><string>app.noda.mac</string>
<key>CFBundleName</key><string>Noda</string>
<key>CFBundleDisplayName</key><string>Noda</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$VERSION</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key>
<array>
  <string>en</string>
  <string>zh-Hans</string>
  <string>zh-Hant</string>
  <string>ja</string>
  <string>ko</string>
  <string>es</string>
  <string>de</string>
  <string>fr</string>
</array>
<key>LSMinimumSystemVersion</key><string>26.0</string>
<key>LSArchitecturePriority</key><array><string>arm64</string></array>
<key>LSApplicationCategoryType</key><string>public.app-category.graphics-design</string>
<key>MDItemKeywords</key><string>Noda, 诺达画板, 諾達畫板, 诺达, whiteboard, diagram, mindmap, excalidraw, 白板, 架构图, 思维导图, ホワイトボード, 화이트보드</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSHumanReadableCopyright</key><string>MIT License</string>
<key>CFBundleDocumentTypes</key>
<array>
  <dict>
    <key>CFBundleTypeName</key><string>Noda Board Document</string>
    <key>CFBundleTypeRole</key><string>Editor</string>
    <key>CFBundleTypeExtensions</key><array><string>noda</string></array>
  </dict>
  <dict>
    <key>CFBundleTypeName</key><string>Excalidraw Diagram</string>
    <key>CFBundleTypeRole</key><string>Editor</string>
    <key>CFBundleTypeExtensions</key><array><string>excalidraw</string></array>
  </dict>
</array>
</dict></plist>
PLIST

if [ -z "${SIGN_IDENTITY:-}" ]; then
  DETECTED_ID="$(security find-identity -v -p codesigning 2>/dev/null | grep -m1 'Developer ID Application:' | sed -E 's/.*"([^"]+)".*/\1/' || true)"
  SIGN_IDENTITY="${DETECTED_ID:--}"
fi

if [ "$SIGN_IDENTITY" != "-" ]; then
  if [ -f "$APP/Contents/Helpers/noda" ]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP/Contents/Helpers/noda"
  fi
  codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP"
  echo "Signed $APP (with bundled noda CLI) using Developer ID (Hardened Runtime)"
else
  if [ -f "$APP/Contents/Helpers/noda" ]; then
    codesign --force --sign - "$APP/Contents/Helpers/noda"
  fi
  codesign --force --sign - "$APP"
  echo "Signed $APP (with bundled noda CLI) using ad-hoc identity"
fi
echo "Built $APP"
