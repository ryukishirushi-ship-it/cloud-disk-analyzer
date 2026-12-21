#!/bin/zsh
set -euo pipefail

ROOT_DIR="${0:A:h:h}"
BUILD_DIR="$ROOT_DIR/build"
APP_NAME="Cloud Disk Analyzer.app"
BUNDLE_ID="org.clouddiskanalyzer.app"
APP_BUNDLE="$BUILD_DIR/$APP_NAME"
VERSION="0.1.0"

MODE="build"
ARCH_FLAGS=()

for arg in "$@"; do
  case "$arg" in
    --install) MODE="install" ;;
    --uninstall) MODE="uninstall" ;;
    --universal) ARCH_FLAGS=(-arch arm64 -arch x86_64) ;;
    --help|-h)
      echo "Usage: ./scripts/build.sh [--universal] [--install | --uninstall]"
      exit 0
      ;;
  esac
done

if [[ "$MODE" == "uninstall" ]]; then
  INSTALL_DIR="${INSTALL_DIR:-$HOME/Applications}"
  rm -rf "$INSTALL_DIR/$APP_NAME"
  defaults delete "$BUNDLE_ID" 2>/dev/null || true
  echo "Uninstalled: $INSTALL_DIR/$APP_NAME (and cleared app preferences)"
  exit 0
fi

mkdir -p "$BUILD_DIR" "$APP_BUNDLE/Contents/MacOS"

echo "Building CloudDiskAnalyzer (${ARCH_FLAGS[*]:-native})..."
clang -fobjc-arc -O2 -Wall -Wextra "${ARCH_FLAGS[@]}" -framework AppKit -lsqlite3 \
  "$ROOT_DIR/src/CloudDiskAnalyzer.m" \
  -o "$BUILD_DIR/CloudDiskAnalyzer"

echo "Building cloud-size CLI (${ARCH_FLAGS[*]:-native})..."
clang -fobjc-arc -O2 -Wall -Wextra "${ARCH_FLAGS[@]}" -framework AppKit \
  "$ROOT_DIR/src/cloud-size.m" \
  -o "$BUILD_DIR/cloud-size"

cp "$BUILD_DIR/CloudDiskAnalyzer" "$APP_BUNDLE/Contents/MacOS/CloudDiskAnalyzer"

cat > "$APP_BUNDLE/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
<key>CFBundleName</key><string>Cloud Disk Analyzer</string>
<key>CFBundleDisplayName</key><string>Cloud Disk Analyzer</string>
<key>CFBundleExecutable</key><string>CloudDiskAnalyzer</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>${VERSION}</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSAppleEventsUsageDescription</key><string>Reads the current Finder selection and window position to display local and cloud storage usage.</string>
</dict></plist>
PL

codesign --force -s - -i "$BUNDLE_ID" "$APP_BUNDLE"

if [[ "$MODE" == "install" ]]; then
  INSTALL_DIR="${INSTALL_DIR:-$HOME/Applications}"
  mkdir -p "$INSTALL_DIR"
  rm -rf "$INSTALL_DIR/$APP_NAME"
  cp -R "$APP_BUNDLE" "$INSTALL_DIR/$APP_NAME"
  echo "Installed: $INSTALL_DIR/$APP_NAME"
else
  echo "Built: $APP_BUNDLE"
  echo "CLI:   $BUILD_DIR/CloudDiskAnalyzer"
  echo "CLI:   $BUILD_DIR/cloud-size"
fi
