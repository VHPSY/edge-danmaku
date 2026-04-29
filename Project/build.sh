#!/bin/zsh
# Build script for EdgeDanmakuApp
# Usage: ./Project/build.sh [--release]
#
# This script wraps `swift build` with the project's recommended flags.
# It uses a scratch path outside the workspace volume to avoid provenance
# and signing noise.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${0:A}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_CONFIG="debug"

if [[ "${1:-}" == "--release" ]]; then
    BUILD_CONFIG="release"
fi

SCRATCH_PATH="/tmp/edge-danmaku-build"

echo "Building EdgeDanmakuApp ($BUILD_CONFIG)..."
echo "Project root: $PROJECT_ROOT"
echo "Scratch path: $SCRATCH_PATH"

cd "$PROJECT_ROOT"

swift build \
    --configuration "$BUILD_CONFIG" \
    --disable-index-store \
    --scratch-path "$SCRATCH_PATH"

echo ""
echo "Build complete."
echo "Executable: $SCRATCH_PATH/arm64-apple-macosx/$BUILD_CONFIG/EdgeDanmakuApp"
