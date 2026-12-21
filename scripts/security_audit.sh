#!/bin/zsh
set -euo pipefail

ROOT_DIR="${0:A:h:h}"
cd "$ROOT_DIR"

FAIL=0

echo "==> 1. Checking for symlinks inside repository..."
SYMLINKS=$(find . -maxdepth 6 -not -path './.git/*' -not -path './build/*' -type l)
if [[ -n "$SYMLINKS" ]]; then
  echo "FAIL: Found symlink(s) in repository:"
  echo "$SYMLINKS"
  FAIL=1
else
  echo "PASS: No symlinks found."
fi

echo "==> 2. Checking tracked/source files for sensitive patterns..."
# Exclude this script and .gitleaks.toml from pattern self-matches
FILES=($(find . -type f \
  -not -path './.git/*' \
  -not -path './build/*' \
  -not -path './scripts/security_audit.sh' \
  -not -path './.gitleaks.toml'))

check_pattern() {
  local label="$1"
  local pattern="$2"
  local hits
  hits=$(grep -EnI "$pattern" "${FILES[@]}" 2>/dev/null || true)
  if [[ -n "$hits" ]]; then
    echo "FAIL: [$label] detected in:"
    echo "$hits" | cut -d: -f1-2 | sort -u
    FAIL=1
  else
    echo "PASS: [$label] clean."
  fi
}

check_pattern "Hardcoded macOS home path" '/Users/[A-Za-z0-9._-]+/'
check_pattern "Personal email address" '[A-Za-z0-9._%+-]+@(gmail|icloud|me|yahoo|outlook|hotmail)\.[A-Za-z]{2,}'
check_pattern "Private key header" 'BEGIN (RSA |EC |OPENSSH |DSA )?PRIVATE KEY'
check_pattern "API key / token prefix" '(sk-[A-Za-z0-9]{16,}|ghp_[A-Za-z0-9]{20,}|gho_[A-Za-z0-9]{20,}|AIza[0-9A-Za-z_-]{30,}|AKIA[0-9A-Z]{16})'
check_pattern "Tailscale CGNAT IP" '\b100\.(6[4-9]|[7-9][0-9]|1[0-1][0-9]|12[0-7])\.[0-9]{1,3}\.[0-9]{1,3}\b'
check_pattern "Personal bundle ID" 'com\.ryuki\.'

echo "==> 3. Checking source code for unexpected network APIs..."
SRC_FILES=($(find ./src -type f))
NET_HITS=$(grep -EnI '(NSURLSession|NSURLConnection|CFNetwork|curl_easy|socket\(|connect\(|getaddrinfo|https?://)' "${SRC_FILES[@]}" 2>/dev/null || true)
if [[ -n "$NET_HITS" ]]; then
  echo "FAIL: Network API or URL detected in src/:"
  echo "$NET_HITS" | cut -d: -f1-2
  FAIL=1
else
  echo "PASS: No network APIs or URLs in src/."
fi

echo "==> 4. Checking for forbidden files (.env, logs, dbs, binaries)..."
FORBIDDEN=$(find . -type f -not -path './.git/*' -not -path './build/*' \( \
  -name '.env' -o -name '*.log' -o -name '*.sqlite*' -o -name '*.db' -o -name '.DS_Store' -o -name '*.pem' -o -name '*.key' \
\))
if [[ -n "$FORBIDDEN" ]]; then
  echo "FAIL: Forbidden file(s) found:"
  echo "$FORBIDDEN"
  FAIL=1
else
  echo "PASS: No forbidden files found."
fi

if (( FAIL != 0 )); then
  echo "SECURITY AUDIT FAILED."
  exit 1
fi

echo "ALL SECURITY AUDIT CHECKS PASSED."
