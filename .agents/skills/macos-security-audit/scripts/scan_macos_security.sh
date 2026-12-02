#!/usr/bin/env bash
set -euo pipefail

TARGET_DIR="${1:-.}"

echo "=========================================================="
echo "  macOS Swift Security & Entitlements Static Audit"
echo "  Target: ${TARGET_DIR}"
echo "=========================================================="

FINDINGS=0

# 1. Validate XML syntax of all .plist, .entitlements, and .xcprivacy files
PLIST_FILES=()
while IFS= read -r -d '' file; do
  PLIST_FILES+=("$file")
done < <(find "$TARGET_DIR" -type f \( -name "*.plist" -o -name "*.entitlements" -o -name "*.xcprivacy" \) \
  -not -path "*/.build/*" \
  -not -path "*/DerivedData/*" \
  -not -path "*/.agents/*" -print0 2>/dev/null || true)

if [ "${#PLIST_FILES[@]}" -gt 0 ]; then
  echo ""
  echo "--- [1/3] Validating ${#PLIST_FILES[@]} Plist / Entitlements / Privacy file(s) ---"
  for plist in "${PLIST_FILES[@]}"; do
    if ! plutil -lint "$plist" >/dev/null 2>&1; then
      echo "[HIGH] Invalid plist XML syntax: $plist"
      plutil -lint "$plist" || true
      FINDINGS=$((FINDINGS + 1))
    fi
  done

  # Check dangerous entitlements & ATS bypasses
  DANGEROUS_PLIST_KEYS='(NSAllowsArbitraryLoads|NSExceptionAllowsInsecureHTTPLoads|disable-library-validation|allow-dyld-environment-variables|allow-unsigned-executable-memory|temporary-exception)'
  PLIST_MATCHES=$(grep -rnE "$DANGEROUS_PLIST_KEYS" "${PLIST_FILES[@]}" 2>/dev/null || true)
  if [ -n "$PLIST_MATCHES" ]; then
    echo "[HIGH] Sensitive Entitlements or ATS keys detected (verify justification):"
    echo "$PLIST_MATCHES"
    FINDINGS=$((FINDINGS + 1))
  fi
else
  echo ""
  echo "--- [1/3] No .plist / .entitlements / .xcprivacy files found yet ---"
fi

# 2. Check Package.swift for unpinned branch dependencies
if [ -f "${TARGET_DIR}/Package.swift" ]; then
  echo ""
  echo "--- [2/3] Checking SwiftPM Dependency Pinning (Package.swift) ---"
  BRANCH_DEPS=$(grep -rnE 'branch:\s*"' "${TARGET_DIR}/Package.swift" 2>/dev/null || true)
  if [ -n "$BRANCH_DEPS" ]; then
    echo "[MEDIUM] Unpinned branch dependency in Package.swift (prefer exact version or commit revision):"
    echo "$BRANCH_DEPS"
    FINDINGS=$((FINDINGS + 1))
  else
    echo "OK: No unpinned branch dependencies in Package.swift."
  fi
else
  echo ""
  echo "--- [2/3] No Package.swift found yet ---"
fi

# 3. Scan Swift source files for common macOS security vulnerabilities
SWIFT_FILES=()
while IFS= read -r -d '' file; do
  SWIFT_FILES+=("$file")
done < <(find "$TARGET_DIR" -type f -name "*.swift" \
  -not -path "*/.build/*" \
  -not -path "*/DerivedData/*" \
  -not -path "*/.agents/*" -print0 2>/dev/null || true)

echo ""
echo "--- [3/3] Scanning ${#SWIFT_FILES[@]} Swift source file(s) ---"

if [ "${#SWIFT_FILES[@]}" -gt 0 ]; then
  scan_swift() {
    local severity="$1"
    local title="$2"
    local regex="$3"
    local hits
    hits=$(grep -rnE "$regex" "${SWIFT_FILES[@]}" 2>/dev/null || true)
    if [ -n "$hits" ]; then
      echo ""
      echo "[${severity}] ${title}:"
      echo "$hits"
      FINDINGS=$((FINDINGS + 1))
    fi
  }

  scan_swift "CRITICAL" "Potential hardcoded secret / API key / private key literal" \
    '(api[_-]?key|secret[_-]?key|access[_-]?token|password|BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY)\s*[:=]\s*"[^"]{8,}"'

  scan_swift "HIGH" "Credentials/tokens stored in UserDefaults or @AppStorage (must use Data Protection Keychain)" \
    '(@AppStorage|UserDefaults\.standard\.(set|string|data))\([^)]*(token|password|secret|apiKey|credential|privateKey)'

  scan_swift "HIGH" "Shell execution via Process(/bin/sh or /bin/zsh -c) — command injection risk" \
    '(/bin/(ba|z)?sh|"/usr/bin/env")'

  scan_swift "HIGH" "Weak / broken cryptographic hash or insecure RNG (MD5, SHA1, rand())" \
    '\b(CC_MD5|CC_SHA1|Insecure\.MD5|Insecure\.SHA1|rand\(\)|srand\()'

  scan_swift "HIGH" "Insecure NSKeyedUnarchiver usage without requiringSecureCoding" \
    'unarchiveTopLevelObjectWithData|unarchiveObject\(with:|requiresSecureCoding\s*=\s*false'

  scan_swift "MEDIUM" "TLS certificate validation override (URLCredential(trust:) in URLSessionDelegate — verify strict pinning!)" \
    'URLCredential\(trust:'

  scan_swift "MEDIUM" "Security-scoped resource started — verify matching defer { stopAccessingSecurityScopedResource() }" \
    'startAccessingSecurityScopedResource\(\)'

  scan_swift "LOW" "Runtime print()/NSLog() usage (prefer os.Logger with privacy redaction)" \
    '\b(print|NSLog)\s*\('
fi

echo ""
echo "=========================================================="
if [ "$FINDINGS" -eq 0 ]; then
  echo "RESULT: PASS — 0 automated security issues flagged."
else
  echo "RESULT: REVIEW NEEDED — ${FINDINGS} category check(s) flagged items for manual inspection."
fi
echo "=========================================================="
