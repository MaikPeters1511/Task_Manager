#!/usr/bin/env bash
set -euo pipefail

# Builds a separate screenshot variant (-DSCREENSHOT_EXPORT, own scratch path) and renders
# the app's views with demo data into docs/screenshots. The shipped app does not contain this code.

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

export CLANG_MODULE_CACHE_PATH="$ROOT_DIR/.build/clang-module-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$ROOT_DIR/.build/swiftpm-module-cache"

SCRATCH="$ROOT_DIR/.build/screenshots"
APP_DIR="$ROOT_DIR/build/Screenshot-Task-Manager.app"
OUT_DIR="$ROOT_DIR/docs/screenshots"

swift build --disable-sandbox -c release --product TaskManagerApp \
  --scratch-path "$SCRATCH" -Xswiftc -DSCREENSHOT_EXPORT

BIN_PATH="$(swift build --disable-sandbox -c release --scratch-path "$SCRATCH" --show-bin-path)/TaskManagerApp"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/TaskManagerApp"
cp "$ROOT_DIR/Config/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$ROOT_DIR/Assets/AppIcon.icns" "$ROOT_DIR/Assets/AppLogo.png" "$APP_DIR/Contents/Resources/"

mkdir -p "$OUT_DIR"
"$APP_DIR/Contents/MacOS/TaskManagerApp" --export-screenshots "$OUT_DIR"
ls -1 "$OUT_DIR"
