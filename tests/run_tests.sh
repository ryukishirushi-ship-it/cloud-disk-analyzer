#!/bin/zsh
set -euo pipefail

ROOT_DIR="${0:A:h:h}"
BIN="$ROOT_DIR/build/CloudDiskAnalyzer"
CLI="$ROOT_DIR/build/cloud-size"

if [[ ! -x "$BIN" || ! -x "$CLI" ]]; then
  echo "Binaries not found. Building first..."
  "$ROOT_DIR/scripts/build.sh"
fi

TMP_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/cda-test.XXXXXX")
OUTSIDE_DIR=$(mktemp -d "${TMPDIR:-/tmp}/cda-outside.XXXXXX")
cleanup() {
  chmod -R u+rwx "$TMP_ROOT" "$OUTSIDE_DIR" 2>/dev/null || true
  rm -rf "$TMP_ROOT" "$OUTSIDE_DIR"
}
trap cleanup EXIT

echo "==> Test 1: Local file measurement"
mkdir -p "$TMP_ROOT/local_basic"
dd if=/dev/zero of="$TMP_ROOT/local_basic/sample_a.bin" bs=1024 count=64 2>/dev/null
dd if=/dev/zero of="$TMP_ROOT/local_basic/sample_b.bin" bs=1024 count=36 2>/dev/null
OUT1=$("$BIN" --print "$TMP_ROOT/local_basic")
echo "$OUT1"
[[ "$OUT1" == *"files=2"* ]] || { echo "FAIL: expected files=2"; exit 1; }
[[ "$OUT1" == *"unknown=0"* ]] || { echo "FAIL: expected unknown=0"; exit 1; }

echo "==> Test 2: Logical size vs physical disk usage (sparse file)"
mkdir -p "$TMP_ROOT/sparse_case"
python3 -c '
import os, sys
p = sys.argv[1]
with open(p, "wb") as f:
    os.ftruncate(f.fileno(), 50 * 1024 * 1024)
' "$TMP_ROOT/sparse_case/sparse_50mb.bin"
OUT2=$("$BIN" --print "$TMP_ROOT/sparse_case")
echo "$OUT2"
# Logical size should be ~52.4 MB while local physical blocks are 0 B (sparse)
[[ "$OUT2" == *"cloud=52.4 MB"* ]] || { echo "FAIL: unexpected logical size"; exit 1; }
[[ "$OUT2" == *"local=0 B"* ]] || { echo "FAIL: physical size should be 0 B for sparse file"; exit 1; }

echo "==> Test 3: Indeterminate cloud doc pointers (.gdoc/.gsheet) reported as unknown"
mkdir -p "$TMP_ROOT/gdoc_case"
printf '{"doc_id":"dummy"}' > "$TMP_ROOT/gdoc_case/spec.gdoc"
printf '{"doc_id":"dummy"}' > "$TMP_ROOT/gdoc_case/budget.gsheet"
OUT3=$("$BIN" --print "$TMP_ROOT/gdoc_case")
echo "$OUT3"
[[ "$OUT3" == *"files=0"* && "$OUT3" == *"unknown=2"* ]] || { echo "FAIL: expected files=0 unknown=2"; exit 1; }

echo "==> Test 4: Symlink is NOT traversed outside target directory"
dd if=/dev/zero of="$OUTSIDE_DIR/external_5mb.bin" bs=1048576 count=5 2>/dev/null
mkdir -p "$TMP_ROOT/symlink_case"
ln -s "$OUTSIDE_DIR" "$TMP_ROOT/symlink_case/link_to_outside"
OUT4=$("$BIN" --print "$TMP_ROOT/symlink_case")
echo "$OUT4"
[[ "$OUT4" == *"files=0"* && "$OUT4" == *"cloud=0 B"* ]] || { echo "FAIL: symlink target was unexpectedly traversed"; exit 1; }

echo "==> Test 5: Permission-denied directory handled gracefully"
mkdir -p "$TMP_ROOT/perm_case/locked"
printf 'secret' > "$TMP_ROOT/perm_case/locked/hidden.txt"
chmod 000 "$TMP_ROOT/perm_case/locked"
OUT5=$("$BIN" --print "$TMP_ROOT/perm_case")
echo "$OUT5"
[[ "$OUT5" == *"unknown=1"* ]] || { echo "FAIL: expected unknown=1 for unreadable dir"; exit 1; }

echo "==> Test 6: Stability with 1,000 files"
mkdir -p "$TMP_ROOT/bulk_case"
python3 -c '
import os, sys
d = sys.argv[1]
for i in range(1000):
    with open(os.path.join(d, f"dummy_{i:04d}.txt"), "wb") as f:
        f.write(b"x" * 1024)
' "$TMP_ROOT/bulk_case"
OUT6=$("$BIN" --print "$TMP_ROOT/bulk_case")
echo "$OUT6"
[[ "$OUT6" == *"files=1000"* && "$OUT6" == *"unknown=0"* ]] || { echo "FAIL: expected files=1000"; exit 1; }

echo "==> Test 7: Standalone cloud-size CLI"
OUT7=$("$CLI" --print "$TMP_ROOT/local_basic")
echo "$OUT7"
[[ "$OUT7" == *"local_basic"* ]] || { echo "FAIL: cloud-size output unexpected"; exit 1; }

echo "==> Test 8: Verify no networking libraries linked"
LINKED=$(otool -L "$BIN")
if echo "$LINKED" | grep -qiE "CFNetwork|Network\.framework|libcurl"; then
  echo "FAIL: Unexpected networking framework linked:"
  echo "$LINKED"
  exit 1
fi
echo "PASS: No networking libraries linked."

echo "ALL ISOLATED TESTS PASSED."
