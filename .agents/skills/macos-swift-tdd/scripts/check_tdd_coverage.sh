#!/usr/bin/env bash
set -euo pipefail

TARGET_DIR="${1:-.}"

echo "=== macOS Swift 6 TDD & Test Suite Check ==="
echo "Scanning directory: ${TARGET_DIR}"

PROD_FILES=()
while IFS= read -r -d '' file; do
  PROD_FILES+=("$file")
done < <(find "$TARGET_DIR/Sources" -type f -name "*.swift" -print0 2>/dev/null || true)

TEST_FILES=()
while IFS= read -r -d '' file; do
  TEST_FILES+=("$file")
done < <(find "$TARGET_DIR/Tests" -type f \( -name "*Tests.swift" -o -name "*Spec.swift" \) -print0 2>/dev/null || true)

echo "Production Swift files : ${#PROD_FILES[@]}"
echo "Test Swift files       : ${#TEST_FILES[@]}"

WARNINGS=0

if [ "${#PROD_FILES[@]}" -gt 0 ] && [ "${#TEST_FILES[@]}" -eq 0 ]; then
  echo "[FAIL] Production Swift files exist without any test files in Tests/! Follow Red-Green-Refactor TDD."
  exit 1
fi

if [ "${#TEST_FILES[@]}" -gt 0 ]; then
  # Check for flaky sleep calls in unit tests
  SLEEP_HITS=$(grep -rnE '(Task\.sleep|Thread\.sleep|\bsleep\()' "${TEST_FILES[@]}" 2>/dev/null || true)
  if [ -n "$SLEEP_HITS" ]; then
    echo "[WARN] Potential flaky sleep() in unit tests (prefer deterministic clocks/mocks):"
    echo "$SLEEP_HITS"
    WARNINGS=$((WARNINGS + 1))
  fi

  TEST_COUNT=$(grep -rnE '@Test\b|func test[A-Z]' "${TEST_FILES[@]}" 2>/dev/null | wc -l | tr -d ' ')
  echo "Detected test cases    : ${TEST_COUNT}"
  if [ "${TEST_COUNT}" -eq 0 ]; then
    echo "[FAIL] Test files found, but 0 @Test / test* functions detected."
    exit 1
  fi
fi

if [ -f "${TARGET_DIR}/Package.swift" ]; then
  echo ""
  echo "Running swift test..."
  (
    cd "$TARGET_DIR"
    CLANG_MODULE_CACHE_PATH="$PWD/.build/clang-module-cache" \
    SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/swiftpm-module-cache" \
    swift test --disable-sandbox
  )
fi

echo ""
if [ "$WARNINGS" -eq 0 ]; then
  echo "PASS: TDD structure and test suite verified cleanly."
else
  echo "PASS WITH WARNINGS: ${WARNINGS} test hygiene warning(s) noted."
fi
