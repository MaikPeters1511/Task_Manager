#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

CONFIG="${1:-release}"
UNIVERSAL="${UNIVERSAL:-0}"
export CLANG_MODULE_CACHE_PATH="$ROOT_DIR/.build/clang-module-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$ROOT_DIR/.build/swiftpm-module-cache"

ARCH_FLAGS=()
if [ "$UNIVERSAL" = "1" ]; then
  ARCH_FLAGS=(--arch arm64 --arch x86_64)
  echo "Building Universal binary (arm64 + x86_64)..."
fi

echo "Building TaskManagerApp ($CONFIG)..."
swift build --disable-sandbox -c "$CONFIG" ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} --product TaskManagerApp

BIN_PATH="$(swift build --disable-sandbox -c "$CONFIG" ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} --show-bin-path)/TaskManagerApp"
APP_DIR="$ROOT_DIR/build/Task-Manager.app"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/TaskManagerApp"
cp "$ROOT_DIR/Config/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$ROOT_DIR/Config/PrivacyInfo.xcprivacy" "$APP_DIR/Contents/Resources/PrivacyInfo.xcprivacy"
cp "$ROOT_DIR/Assets/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
cp "$ROOT_DIR/Assets/AppLogo.png" "$APP_DIR/Contents/Resources/AppLogo.png"

codesign --force --sign - --options runtime "$APP_DIR"

echo "Architectures: $(lipo -archs "$APP_DIR/Contents/MacOS/TaskManagerApp")"
echo "Built app bundle at: $APP_DIR"
