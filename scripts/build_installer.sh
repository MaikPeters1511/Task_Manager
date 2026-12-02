#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="${VERSION:-1.0.0}"
DIST_DIR="$ROOT_DIR/dist"
APP_DIR="$ROOT_DIR/build/Task-Manager.app"

UNIVERSAL="${UNIVERSAL:-1}" bash "$ROOT_DIR/scripts/build_app_bundle.sh" release

rm -rf "$DIST_DIR" "$ROOT_DIR/build/pkgroot" "$ROOT_DIR/build/dmgroot"
mkdir -p "$DIST_DIR" "$ROOT_DIR/build/pkgroot/Applications" "$ROOT_DIR/build/dmgroot"

# --- .pkg installer ---
cp -R "$APP_DIR" "$ROOT_DIR/build/pkgroot/Applications/"
pkgbuild \
  --root "$ROOT_DIR/build/pkgroot" \
  --identifier "com.maik.taskmanager" \
  --version "$VERSION" \
  --install-location "/" \
  "$ROOT_DIR/build/Task-Manager-Component.pkg"

sed "s/version=\"1.0.0\"/version=\"$VERSION\"/" "$ROOT_DIR/Config/installer/distribution.xml" > "$ROOT_DIR/build/distribution.xml"

productbuild \
  --distribution "$ROOT_DIR/build/distribution.xml" \
  --resources "$ROOT_DIR/Config/installer" \
  --package-path "$ROOT_DIR/build" \
  "$DIST_DIR/Task-Manager-$VERSION.pkg"

# --- .dmg drag & drop image ---
cp -R "$APP_DIR" "$ROOT_DIR/build/dmgroot/"
ln -s /Applications "$ROOT_DIR/build/dmgroot/Applications"
hdiutil create \
  -volname "Task-Manager" \
  -srcfolder "$ROOT_DIR/build/dmgroot" \
  -ov -format UDZO \
  "$DIST_DIR/Task-Manager-$VERSION.dmg"

echo "Fertig:"
ls -lh "$DIST_DIR"
