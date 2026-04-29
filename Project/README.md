# Project Build & Packaging

This directory contains scripts and metadata for building and packaging EdgeDanmakuApp outside of a full Xcode environment.

## Files

| File | Purpose |
|---|---|
| `build.sh` | Wraps `swift build` with project-recommended flags and scratch path. |
| `package.sh` | Assembles a `.app` bundle from the SwiftPM build output. |
| `release.sh` | **Unified pipeline:** build → package → (optional sign → DMG) in one command. |
| `sign.sh` | Code-sign wrapper; requires `CODESIGN_IDENTITY` env var and a Developer ID. |
| `dmg.sh` | Creates a compressed read-only `.dmg` installer with `/Applications` symlink. |
| `notarize.sh` | Notarization wrapper with `--dry-run`; submits, staples, and validates a signed DMG when Apple credentials are available. |
| `Info.plist` | Bundle metadata for the assembled `.app`, including `LSUIElement`. |
| `EdgeDanmakuApp.entitlements` | Entitlements placeholder for future signed distribution. |

## Quick Start

### One-command release pipeline

```bash
# Local build (stops after ad-hoc sealed packaging)
./Project/release.sh

# No-op release plan check
./Project/release.sh --dry-run

# Release configuration with signing (requires CODESIGN_IDENTITY)
export CODESIGN_IDENTITY="Developer ID Application: Your Name"
./Project/release.sh --release
```

### Individual steps (if you prefer granularity)

```bash
# Build
./Project/build.sh

# Package as .app bundle (uses the last build output)
./Project/package.sh

# Sign (requires CODESIGN_IDENTITY environment variable)
export CODESIGN_IDENTITY="Developer ID Application: Your Name"
./Project/sign.sh

# Create DMG
./Project/dmg.sh

# Notarize signed release DMG (requires credentials)
./Project/notarize.sh --dry-run
NOTARYTOOL_PROFILE="edge-danmaku-notary" ./Project/notarize.sh
```

## Limitations

- `package.sh` performs an ad-hoc local bundle seal so `codesign --verify` can validate bundle structure after packaging.
- These scripts do **not** perform Developer ID signing or notarization by default.
- The resulting `.app` bundle is not Developer ID signed and can still be blocked by Gatekeeper on first launch.
- For personal/local use, remove the quarantine attribute after packaging:
  ```bash
  xattr -rd com.apple.quarantine EdgeDanmakuApp.app
  ```
- For distribution to others, you must codesign with a valid Apple Developer ID and notarize via Apple notary service. This requires Xcode, a paid Apple Developer account, and `NOTARYTOOL_PROFILE` or `APPLE_ID + TEAM_ID + APP_PASSWORD`.
- `dmg.sh` works for ad-hoc signed local/review images. `sign.sh` still requires a Developer ID and will fail until signing credentials are available.

## Why SwiftPM Instead of Xcode?

The current environment does not have a full Xcode installation. The project uses Swift Package Manager (`Package.swift`) as the canonical build system, which works with the CommandLineTools toolchain. This is sufficient for local development, testing, and personal use.
