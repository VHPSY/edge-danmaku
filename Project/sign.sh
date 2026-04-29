#!/bin/zsh
# sign.sh — Code-sign wrapper for EdgeDanmakuApp
# Usage: CODESIGN_IDENTITY="Developer ID Application: Your Name" ./Project/sign.sh
#
# Prerequisites:
#   - A valid Apple Developer ID certificate installed in your Keychain.
#   - The .app bundle already exists (run ./Project/package.sh first).
#   - This script does NOT handle notarization (see Docs/release/signing-next-steps.md).
#
# This script is a scaffold: it will FAIL if you do not have a Developer ID.
# It is provided so the exact signing flags are documented and reproducible.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${0:A}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BUNDLE_DIR="$PROJECT_ROOT/EdgeDanmakuApp.app"
ENTITLEMENTS="$PROJECT_ROOT/Project/EdgeDanmakuApp.entitlements"

# ---------------------------------------------------------------------------
# Hard gate: require explicit identity
# ---------------------------------------------------------------------------

if [[ -z "${CODESIGN_IDENTITY:-}" ]]; then
    echo "ERROR: CODESIGN_IDENTITY is not set."
    echo ""
    echo "To sign, you need an Apple Developer ID certificate."
    echo "Find your identity with:"
    echo "  security find-identity -v -p codesigning"
    echo ""
    echo "Then run:"
    echo "  CODESIGN_IDENTITY=\"Developer ID Application: Your Name\" ./Project/sign.sh"
    echo ""
    echo "If you do not have a Developer ID, you cannot sign for distribution."
    echo "Use the ad-hoc signed local bundle locally: ./Project/package.sh"
    exit 1
fi

# ---------------------------------------------------------------------------
# Verify bundle exists
# ---------------------------------------------------------------------------

if [[ ! -d "$BUNDLE_DIR" ]]; then
    echo "ERROR: Bundle not found at $BUNDLE_DIR"
    echo "Run ./Project/package.sh first."
    exit 1
fi

if [[ ! -f "$ENTITLEMENTS" ]]; then
    echo "ERROR: Entitlements file not found at $ENTITLEMENTS"
    exit 1
fi

# ---------------------------------------------------------------------------
# Sign
# ---------------------------------------------------------------------------

echo "Signing EdgeDanmakuApp.app..."
echo "  Identity: $CODESIGN_IDENTITY"
echo "  Entitlements: $ENTITLEMENTS"
echo ""

codesign \
    --force \
    --deep \
    --options runtime \
    --entitlements "$ENTITLEMENTS" \
    --sign "$CODESIGN_IDENTITY" \
    "$BUNDLE_DIR"

# ---------------------------------------------------------------------------
# Verify
# ---------------------------------------------------------------------------

echo ""
echo "Verifying signature..."
codesign --verify --deep --strict "$BUNDLE_DIR"
codesign -dvv "$BUNDLE_DIR"

echo ""
echo "Signing complete."
echo ""
echo "Next step for distribution: notarize the bundle."
echo "See Docs/release/signing-next-steps.md for the full notarization workflow."
