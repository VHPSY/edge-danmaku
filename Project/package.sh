#!/bin/zsh
# Package script for EdgeDanmakuApp
# Usage: ./Project/package.sh [--release]
#
# Creates a local .app bundle from the SwiftPM build output.
# The bundle is ad-hoc signed so macOS bundle verification has a sealed
# structure. Developer ID signing and notarization are NOT handled here.
#
# Prerequisites:
#   - swift build succeeds (run ./Project/build.sh first if needed)
#   - This script is run from the project root

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${0:A}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_CONFIG="debug"

if [[ "${1:-}" == "--release" ]]; then
    BUILD_CONFIG="release"
fi

SCRATCH_PATH="/tmp/edge-danmaku-build"
EXECUTABLE="$SCRATCH_PATH/arm64-apple-macosx/$BUILD_CONFIG/EdgeDanmakuApp"
BUNDLE_NAME="EdgeDanmakuApp.app"
BUNDLE_DIR="$PROJECT_ROOT/$BUNDLE_NAME"
INFO_PLIST_SRC="$PROJECT_ROOT/Project/Info.plist"
STAGING_ROOT="$(mktemp -d "/tmp/edge-danmaku-package.XXXXXX")"
STAGING_BUNDLE_DIR="$STAGING_ROOT/$BUNDLE_NAME"

cleanup() {
    rm -rf "$STAGING_ROOT"
}

trap cleanup EXIT

echo "Packaging EdgeDanmakuApp ($BUILD_CONFIG)..."

# Verify executable exists
if [[ ! -f "$EXECUTABLE" ]]; then
    echo "Error: executable not found at $EXECUTABLE"
    echo "Run ./Project/build.sh${1:+ $1} first."
    exit 1
fi

# Verify Info.plist source exists
if [[ ! -f "$INFO_PLIST_SRC" ]]; then
    echo "Error: Info.plist not found at $INFO_PLIST_SRC"
    exit 1
fi

# Create bundle structure in /tmp first. The project can live on an external
# volume that adds provenance attributes; signing there can fail before verify.
mkdir -p "$STAGING_BUNDLE_DIR/Contents/MacOS"

# Copy executable
cp "$EXECUTABLE" "$STAGING_BUNDLE_DIR/Contents/MacOS/EdgeDanmakuApp"
chmod +x "$STAGING_BUNDLE_DIR/Contents/MacOS/EdgeDanmakuApp"

# Copy Info.plist
cp "$INFO_PLIST_SRC" "$STAGING_BUNDLE_DIR/Contents/Info.plist"

# External volumes can attach Finder/provenance extended attributes during
# manual bundle assembly. Strip them before signing so the local seal is stable.
echo "Clearing staging bundle extended attributes before signing..."
xattr -cr "$STAGING_BUNDLE_DIR" 2>/dev/null || true

# Seal the manually assembled bundle with an ad-hoc signature. This is not a
# Developer ID signature, but it avoids a malformed bundle signature state where
# `codesign --verify --deep --strict` reports missing resource sealing.
echo "Ad-hoc signing staging bundle..."
codesign --force --deep --sign - "$STAGING_BUNDLE_DIR"

echo "Verifying staging bundle seal..."
codesign --verify --deep --strict "$STAGING_BUNDLE_DIR"

# Replace existing bundle only after the staging bundle is signed and verified.
if [[ -d "$BUNDLE_DIR" ]]; then
    echo "Removing existing bundle: $BUNDLE_DIR"
    if pgrep -x EdgeDanmakuApp >/dev/null 2>&1; then
        echo "Stopping running EdgeDanmakuApp before replacing bundle..."
        pkill -x EdgeDanmakuApp || true
        sleep 1
    fi
    rm -rf "$BUNDLE_DIR"
fi

echo "Copying signed staging bundle to project root..."
ditto --noextattr --noqtn "$STAGING_BUNDLE_DIR" "$BUNDLE_DIR"
xattr -cr "$BUNDLE_DIR" 2>/dev/null || true

echo "Verifying project-root bundle seal..."
if ! VERIFY_OUTPUT=$(codesign --verify --deep --strict "$BUNDLE_DIR" 2>&1); then
    if [[ "$VERIFY_OUTPUT" == *"resource fork, Finder information, or similar detritus not allowed"* ]]; then
        echo "WARNING: local bundle seal verification is blocked by external-volume extended attributes."
        echo "         The DMG verifier checks the mounted bundle after image creation."
    else
        echo "$VERIFY_OUTPUT"
        exit 1
    fi
fi

echo ""
echo "Bundle created: $BUNDLE_DIR"
echo ""
echo "IMPORTANT DISTRIBUTION NOTES:"
echo "  - This bundle is ad-hoc signed for local bundle integrity only."
echo "  - It is NOT Developer ID signed or notarized; Gatekeeper can still block it on first launch."
echo "  - To run locally, right-click the app and choose Open, or run:"
echo "      xattr -rd com.apple.quarantine \"$BUNDLE_DIR\""
echo "  - Full Developer ID signing + notarization requires an Apple Developer account and Xcode."
echo "  - For true distribution, sign with: codesign --force --deep --sign \"Developer ID\" ..."
echo ""
echo "Next steps:"
echo "  1. Test the bundle locally: open \"$BUNDLE_DIR\""
echo "  2. If Gatekeeper blocks it: xattr -rd com.apple.quarantine \"$BUNDLE_DIR\""
echo "  3. For distribution, codesign and notarize via Apple Developer workflow."
