#!/bin/zsh
# notarize.sh — Submit and staple a signed EdgeDanmakuApp DMG.
# Usage:
#   ./Project/notarize.sh [--dmg EdgeDanmakuApp-release.dmg] [--dry-run]
#
# Credential options:
#   NOTARYTOOL_PROFILE="profile-name" ./Project/notarize.sh
#   APPLE_ID="you@example.com" TEAM_ID="TEAMID" APP_PASSWORD="app-specific-password" ./Project/notarize.sh
#
# This script requires a signed DMG. Use --dry-run to verify local inputs and
# credential shape without submitting anything to Apple.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${0:A}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
DMG_PATH="$PROJECT_ROOT/EdgeDanmakuApp-release.dmg"
STAPLE_TARGET=""
DRY_RUN=0

usage() {
    sed -n '2,12p' "$0"
}

while [[ "$#" -gt 0 ]]; do
    case "$1" in
        --dmg)
            shift
            DMG_PATH="${1:-}"
            ;;
        --staple-target)
            shift
            STAPLE_TARGET="${1:-}"
            ;;
        --dry-run)
            DRY_RUN=1
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            echo "ERROR: Unknown argument: $1"
            usage
            exit 2
            ;;
    esac
    shift
done

if [[ -z "$STAPLE_TARGET" ]]; then
    STAPLE_TARGET="$DMG_PATH"
fi

echo "========================================"
echo "EdgeDanmakuApp Notarization"
echo "========================================"
echo "dmg=$DMG_PATH"
echo "staple_target=$STAPLE_TARGET"
echo "dry_run=$DRY_RUN"
echo ""

if [[ ! -f "$DMG_PATH" ]]; then
    echo "ERROR: DMG not found: $DMG_PATH"
    echo "Build a signed release DMG first:"
    echo "  export CODESIGN_IDENTITY=\"Developer ID Application: Your Name (TEAMID)\""
    echo "  ./Project/release.sh --release"
    exit 1
fi

if ! command -v xcrun >/dev/null 2>&1; then
    echo "ERROR: xcrun not found. Install/select full Xcode before notarization."
    exit 1
fi

if ! xcrun notarytool --help >/dev/null 2>&1; then
    echo "ERROR: xcrun notarytool is unavailable. Install/select full Xcode before notarization."
    exit 1
fi

if ! xcrun -find stapler >/dev/null 2>&1; then
    echo "ERROR: xcrun stapler is unavailable. Install/select full Xcode before notarization."
    exit 1
fi

NOTARY_ARGS=()
if [[ -n "${NOTARYTOOL_PROFILE:-}" ]]; then
    NOTARY_ARGS=(--keychain-profile "$NOTARYTOOL_PROFILE")
    echo "credentials_mode=keychain_profile"
elif [[ -n "${APPLE_ID:-}" && -n "${TEAM_ID:-}" && -n "${APP_PASSWORD:-}" ]]; then
    NOTARY_ARGS=(--apple-id "$APPLE_ID" --team-id "$TEAM_ID" --password "$APP_PASSWORD")
    echo "credentials_mode=apple_id_team_password"
    echo "credential_warning=APP_PASSWORD may be visible to local process inspection while notarytool runs; prefer NOTARYTOOL_PROFILE for repeatable distribution."
else
    echo "ERROR: Notarization credentials are missing."
    echo "Use either:"
    echo "  NOTARYTOOL_PROFILE=\"profile-name\" ./Project/notarize.sh"
    echo "or:"
    echo "  APPLE_ID=\"you@example.com\" TEAM_ID=\"TEAMID\" APP_PASSWORD=\"app-specific-password\" ./Project/notarize.sh"
    exit 1
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "notarytool_available=PASS"
    echo "stapler_available=PASS"
    echo "notarize_target_exists=PASS"
    echo "notarize_dry_run=PASS"
    echo ""
    echo "Dry run only. No data was submitted to Apple."
    exit 0
fi

echo ""
echo "Submitting DMG to Apple Notary Service..."
xcrun notarytool submit "$DMG_PATH" "${NOTARY_ARGS[@]}" --wait

echo ""
echo "Stapling notarization ticket..."
xcrun stapler staple "$STAPLE_TARGET"

echo ""
echo "Validating stapled artifact..."
xcrun stapler validate "$STAPLE_TARGET"

echo ""
echo "Notarization complete."
