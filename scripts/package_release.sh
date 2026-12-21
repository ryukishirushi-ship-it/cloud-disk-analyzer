#!/bin/zsh
set -euo pipefail

ROOT_DIR="${0:A:h:h}"
VERSION="${1:-0.1.0}"
DIST_DIR="$ROOT_DIR/dist"
STAGE_DIR="$DIST_DIR/stage-v${VERSION}"
ZIP_NAME="CloudDiskAnalyzer-v${VERSION}-macos-universal.zip"

rm -rf "$DIST_DIR"
mkdir -p "$STAGE_DIR"

echo "==> Building Universal Binary (arm64 + x86_64)..."
"$ROOT_DIR/scripts/build.sh" --universal

echo "==> Verifying architectures and binary hygiene..."
lipo -info "$ROOT_DIR/build/CloudDiskAnalyzer" "$ROOT_DIR/build/cloud-size"
if strings "$ROOT_DIR/build/CloudDiskAnalyzer" "$ROOT_DIR/build/cloud-size" | grep -iE "/Users/[A-Za-z0-9._-]+/|@gmail\.com|@icloud\.com|100\.(6[4-9]|[7-9][0-9]|1[0-1][0-9]|12[0-7])\."; then
  echo "FAIL: Personal or sensitive string found in binary!"
  exit 1
fi
echo "PASS: Binaries contain no personal strings."

cp -R "$ROOT_DIR/build/Cloud Disk Analyzer.app" "$STAGE_DIR/"
cp "$ROOT_DIR/build/CloudDiskAnalyzer" "$STAGE_DIR/cloud-disk-analyzer"
cp "$ROOT_DIR/build/cloud-size" "$STAGE_DIR/cloud-size"
cp "$ROOT_DIR/LICENSE" "$ROOT_DIR/README.md" "$ROOT_DIR/README.ja.md" "$ROOT_DIR/PRIVACY.md" "$ROOT_DIR/SECURITY.md" "$STAGE_DIR/"

(cd "$STAGE_DIR" && ditto -c -k --sequesterRsrc --keepParent . "$DIST_DIR/$ZIP_NAME")
(cd "$DIST_DIR" && shasum -a 256 "$ZIP_NAME" > SHA256SUMS.txt)
rm -rf "$STAGE_DIR"

echo "==> Release artifacts created:"
ls -lh "$DIST_DIR"
cat "$DIST_DIR/SHA256SUMS.txt"
