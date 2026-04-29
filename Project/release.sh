#!/bin/zsh
# release.sh — Unified build → package → optional sign → optional DMG pipeline
# Usage: ./Project/release.sh [--release] [--dry-run]
#
# This script composes the existing build.sh, package.sh, sign.sh, and dmg.sh
# into a single command. It only attempts signing when CODESIGN_IDENTITY is
# present in the environment.
#
# Without CODESIGN_IDENTITY:
#   build → package/ad-hoc seal → stop (with clear next steps)
# With CODESIGN_IDENTITY:
#   build → package → sign → dmg
#
# Honest behavior: never pretends to sign without a Developer ID.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${0:A}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_CONFIG="debug"
DRY_RUN=0

usage() {
    sed -n '2,15p' "$0"
}

for arg in "$@"; do
    case "$arg" in
        --release)
            BUILD_CONFIG="release"
            ;;
        --dry-run)
            DRY_RUN=1
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            echo "ERROR: Unknown argument: $arg"
            usage
            exit 2
            ;;
    esac
done

CONFIG_ARGS=()
if [[ "$BUILD_CONFIG" == "release" ]]; then
    CONFIG_ARGS=(--release)
fi

if [[ "$BUILD_CONFIG" == "release" ]]; then
    DMG_NAME="EdgeDanmakuApp-release.dmg"
else
    DMG_NAME="EdgeDanmakuApp.dmg"
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "========================================"
    echo "EdgeDanmakuApp Release Pipeline Dry Run"
    echo "========================================"
    echo "project=$PROJECT_ROOT"
    echo "configuration=$BUILD_CONFIG"
    echo "build_script=$SCRIPT_DIR/build.sh"
    echo "package_script=$SCRIPT_DIR/package.sh"
    echo "sign_script=$SCRIPT_DIR/sign.sh"
    echo "dmg_script=$SCRIPT_DIR/dmg.sh"
    echo "notarize_script=$SCRIPT_DIR/notarize.sh"
    echo ""
    echo "planned_step_1=build (${SCRIPT_DIR}/build.sh ${CONFIG_ARGS[*]:-})"
    echo "planned_step_2=package (${SCRIPT_DIR}/package.sh ${CONFIG_ARGS[*]:-})"

    if [[ -z "${CODESIGN_IDENTITY:-}" ]]; then
        echo "planned_step_3=stop_ad_hoc_local_bundle (CODESIGN_IDENTITY missing)"
        echo "planned_step_4=skip_dmg_for_signed_distribution"
        echo "planned_next=local ad-hoc signed app only"
    else
        echo "planned_step_3=sign (${SCRIPT_DIR}/sign.sh)"
        echo "planned_step_4=dmg (${SCRIPT_DIR}/dmg.sh ${CONFIG_ARGS[*]:-})"
        echo "planned_next=notarize (${SCRIPT_DIR}/notarize.sh --dmg ${PROJECT_ROOT}/${DMG_NAME} --dry-run)"
    fi

    echo ""
    echo "release_dry_run=PASS"
    echo "No files were built, packaged, signed, notarized, stapled, or overwritten."
    exit 0
fi

# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

echo "========================================"
echo "EdgeDanmakuApp Release Pipeline"
echo "========================================"
echo ""

"$SCRIPT_DIR/build.sh" "${CONFIG_ARGS[@]}"

# ---------------------------------------------------------------------------
# Package
# ---------------------------------------------------------------------------

echo ""
echo "----------------------------------------"
echo "[2/4] Packaging .app bundle..."
echo "----------------------------------------"
"$SCRIPT_DIR/package.sh" "${CONFIG_ARGS[@]}"

# ---------------------------------------------------------------------------
# Sign (gated on CODESIGN_IDENTITY)
# ---------------------------------------------------------------------------

if [[ -z "${CODESIGN_IDENTITY:-}" ]]; then
    echo ""
    echo "========================================"
    echo "Ad-hoc signed local bundle ready"
    echo "========================================"
    echo ""
    echo "Bundle: $PROJECT_ROOT/EdgeDanmakuApp.app"
    echo "Signature: ad-hoc local seal only; not Developer ID signed"
    echo ""
    echo "Next steps for local use:"
    echo "  open \"$PROJECT_ROOT/EdgeDanmakuApp.app\""
    echo "  # If Gatekeeper blocks:"
    echo "  xattr -rd com.apple.quarantine \"$PROJECT_ROOT/EdgeDanmakuApp.app\""
    echo ""
    echo "To produce a signed / distributable build:"
    echo "  1. Obtain an Apple Developer ID certificate."
    echo "  2. Run:"
    echo "       export CODESIGN_IDENTITY=\"Developer ID Application: Your Name\""
    echo "       ./Project/release.sh ${CONFIG_ARGS[*]:-}"
    echo ""
    echo "See Docs/release/signing-next-steps.md for the full workflow."
    echo ""
    exit 0
fi

echo ""
echo "----------------------------------------"
echo "[3/4] Signing bundle..."
echo "----------------------------------------"
"$SCRIPT_DIR/sign.sh"

# ---------------------------------------------------------------------------
# DMG
# ---------------------------------------------------------------------------

echo ""
echo "----------------------------------------"
echo "[4/4] Creating DMG..."
echo "----------------------------------------"
"$SCRIPT_DIR/dmg.sh" "${CONFIG_ARGS[@]}"

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------

echo ""
echo "========================================"
echo "Release artifacts ready"
echo "========================================"
echo ""
echo "Signed bundle: $PROJECT_ROOT/EdgeDanmakuApp.app"
echo "DMG installer: $PROJECT_ROOT/$DMG_NAME"
echo ""
echo "Next step for distribution: notarize the DMG with:"
echo "  ./Project/notarize.sh --dmg \"$PROJECT_ROOT/$DMG_NAME\" --dry-run"
echo "See Docs/release/signing-next-steps.md for the notarization workflow."
echo ""
