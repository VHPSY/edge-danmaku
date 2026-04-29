#!/bin/zsh
# dmg.sh — Create a compressed read-only .dmg for EdgeDanmakuApp
# Usage: ./Project/dmg.sh [--release]
#
# Prerequisites:
#   - The .app bundle exists (run ./Project/package.sh first).
#   - This script does NOT sign or notarize. It only assembles the installer image.
#
# Output:
#   - EdgeDanmakuApp.dmg in the project root (or EdgeDanmakuApp-release.dmg).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${0:A}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_CONFIG="debug"

if [[ "${1:-}" == "--release" ]]; then
    BUILD_CONFIG="release"
fi

BUNDLE_DIR="$PROJECT_ROOT/EdgeDanmakuApp.app"
if [[ "$BUILD_CONFIG" == "release" ]]; then
    DMG_NAME="EdgeDanmakuApp-release.dmg"
else
    DMG_NAME="EdgeDanmakuApp.dmg"
fi
DMG_PATH="$PROJECT_ROOT/$DMG_NAME"
TEMP_DMG="/tmp/edge-danmaku-temp.dmg"
MOUNT_POINT="/tmp/edge-danmaku-dmg-mount"

# ---------------------------------------------------------------------------
# Verify bundle exists
# ---------------------------------------------------------------------------

if [[ ! -d "$BUNDLE_DIR" ]]; then
    echo "ERROR: Bundle not found at $BUNDLE_DIR"
    echo "Run ./Project/package.sh${1:+ $1} first."
    exit 1
fi

# ---------------------------------------------------------------------------
# Clean previous artifacts
# ---------------------------------------------------------------------------

if [[ -f "$DMG_PATH" ]]; then
    echo "Removing existing DMG: $DMG_PATH"
    rm -f "$DMG_PATH"
fi

rm -f "$TEMP_DMG"
rm -rf "$MOUNT_POINT"

# ---------------------------------------------------------------------------
# Create temporary DMG
# ---------------------------------------------------------------------------

APP_SIZE_KB=$(du -sk "$BUNDLE_DIR" | awk '{print $1}')
PADDING_KB=51200  # ~50 MB padding for window metadata / background / icons
DMG_SIZE_KB=$((APP_SIZE_KB + PADDING_KB))

echo "Creating temporary DMG (${DMG_SIZE_KB} KB)..."
hdiutil create \
    -srcfolder "$BUNDLE_DIR" \
    -volname "EdgeDanmakuApp" \
    -fs HFS+ \
    -format UDRW \
    -size "${DMG_SIZE_KB}k" \
    "$TEMP_DMG"

# ---------------------------------------------------------------------------
# Mount and add /Applications symlink
# ---------------------------------------------------------------------------

mkdir -p "$MOUNT_POINT"
echo "Mounting temporary DMG..."
hdiutil attach "$TEMP_DMG" -mountpoint "$MOUNT_POINT" -nobrowse -quiet

# Create symlink to /Applications for drag-to-install UX
ln -s /Applications "$MOUNT_POINT/Applications"

# Detach
hdiutil detach "$MOUNT_POINT" -quiet
rm -rf "$MOUNT_POINT"

# ---------------------------------------------------------------------------
# Convert to compressed read-only DMG
# ---------------------------------------------------------------------------

echo "Compressing to read-only DMG..."
hdiutil convert "$TEMP_DMG" -format UDZO -o "$DMG_PATH"
rm -f "$TEMP_DMG"

echo ""
echo "DMG created: $DMG_PATH"
echo ""
echo "IMPORTANT DISTRIBUTION NOTES:"
echo "  - The app inside the DMG is only ad-hoc signed unless you ran sign.sh first."
echo "  - Ad-hoc signing seals the local bundle but is not Developer ID distribution signing."
echo "  - If Developer ID signed, Gatekeeper will still require notarization for smooth launch."
echo "  - See Docs/release/signing-next-steps.md for the full distribution workflow."
