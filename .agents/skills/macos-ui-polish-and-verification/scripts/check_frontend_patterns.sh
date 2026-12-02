#!/usr/bin/env bash
set -euo pipefail

TARGET_DIR="${1:-.}"

echo "=== macOS SwiftUI / AppKit Frontend Pattern Check ==="
echo "Scanning directory: ${TARGET_DIR}"

SWIFT_FILES=()
while IFS= read -r -d '' file; do
  SWIFT_FILES+=("$file")
done < <(find "$TARGET_DIR" -type f -name "*.swift" \
  -not -path "*/.build/*" \
  -not -path "*/DerivedData/*" \
  -not -path "*/.agents/*" -print0 2>/dev/null || true)

if [ "${#SWIFT_FILES[@]}" -eq 0 ]; then
  echo "INFO: No Swift source files found yet in ${TARGET_DIR}."
  exit 0
fi

WARNINGS=0

check_pattern() {
  local label="$1"
  local regex="$2"
  local matches
  matches=$(grep -rnE "$regex" "${SWIFT_FILES[@]}" 2>/dev/null || true)
  if [ -n "$matches" ]; then
    echo ""
    echo "[WARN] ${label}:"
    echo "$matches"
    WARNINGS=$((WARNINGS + 1))
  fi
}

# 1. Deprecated / iOS-centric navigation & presentation APIs on macOS
check_pattern "Deprecated NavigationView found (prefer NavigationSplitView or NavigationStack on macOS)" '\bNavigationView\s*\{'
check_pattern "iOS-only UIKit import or UIScreen/UIDevice usage in macOS code" '\b(import UIKit|UIScreen\.|UIDevice\.|UIApplication\.)'

# 2. Legacy Observation vs modern @Observable
check_pattern "Legacy ObservableObject/@Published/@StateObject (prefer @Observable + @MainActor in Swift 6 unless Combine is required)" '\b(ObservableObject|@StateObject|@ObservedObject)\b'

# 3. Hardcoded RGB/Hex colors instead of semantic/asset colors
check_pattern "Hardcoded Color(red:green:blue:) or Color.white/.black (verify Dark Mode & High Contrast legibility)" 'Color\(\s*(red:|#)|Color\.(white|black)\b'

# 4. Icon-only Image(systemName:) inside Button without label title
check_pattern "Button wrapping raw Image(systemName:) — prefer Button(\"Title\", systemImage: ...) or ensure .accessibilityLabel is attached" 'Button\s*\{\s*[^}]*\}\s*label:\s*\{\s*Image\(systemName:'

# 5. DateFormatter allocation inside SwiftUI views
check_pattern "DateFormatter() instantiation (avoid allocating inside View.body; prefer .formatted() FormatStyle)" '\bDateFormatter\(\)'

echo ""
if [ "$WARNINGS" -eq 0 ]; then
  echo "PASS: All checked macOS frontend patterns look clean across ${#SWIFT_FILES[@]} Swift file(s)."
else
  echo "DONE: Found ${WARNINGS} frontend pattern category warning(s) to review."
fi
