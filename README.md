# Edge Danmaku

Edge Danmaku is a native macOS bottom-screen ticker for reading text as a compact, TV-news-style subtitle stream.

It turns plain text, Markdown, HTML, RTF, and PDF documents into a single-line scrolling ribbon that stays at the bottom edge of the primary display. It is designed for lightweight reading, quick glances, and long-form text playback without opening a full reader window.

## Screenshots

### Single-line ticker

![Single-line ticker](Docs/screenshots/ticker-hidden.png)

### Hover-revealed seek bar

![Hover-revealed seek bar](Docs/screenshots/ticker-progress-visible.png)

### Inline playback and font controls

![Inline controls](Docs/screenshots/inline-controls.png)

## Features

- Native macOS app built with Swift, AppKit, Swift Package Manager, and Core Animation.
- Bottom-resident ribbon with compact 50 pt default height.
- Single-line news-ticker playback with compact spacing between text chunks.
- Drag-and-drop import for TXT, Markdown, HTML, RTF, and PDF files.
- Inline controls for replay, play/pause, skip, density, and ticker font size.
- Full-width subtitle-surface seek bar that appears on hover.
- Persistent preferences for ribbon height, playback rate, ticker font size, and hotkeys.
- Accessibility-powered window avoidance for keeping tiled or maximized windows above the ribbon when permission is granted.
- Primary-display pinning for multi-display setups.

## Requirements

- macOS 14 or later.
- Xcode Command Line Tools with Swift 6.1-compatible toolchain.
- Accessibility permission is optional but recommended for adaptive window avoidance.

## Build

Use the project scripts from the repository root:

```bash
./Project/build.sh --release
```

The build script uses `/tmp/edge-danmaku-build` as the SwiftPM scratch path so build artifacts stay outside the source tree.

To run tests:

```bash
swift test --disable-index-store --scratch-path /tmp/edge-danmaku-build
```

To assemble a local `.app` bundle:

```bash
./Project/package.sh --release
```

The packaged app is ad-hoc signed for local use. It is not Developer ID signed or notarized.

## Run Locally

After packaging:

```bash
open EdgeDanmakuApp.app
```

If macOS quarantine blocks the local build:

```bash
xattr -rd com.apple.quarantine EdgeDanmakuApp.app
open EdgeDanmakuApp.app
```

Drop a supported document onto the ribbon to start playback.

## Repository Layout

```text
App/       Application source
Tests/     Swift test suites
Project/   Build, package, signing, and release helper scripts
Samples/   Small sample documents for local testing
Docs/      Public screenshots
```

## Distribution Notes

`Project/package.sh` creates an ad-hoc signed app bundle for local review. Public distribution to other Macs requires Developer ID signing and Apple notarization. The helper scripts in `Project/` include signing, DMG, and notarization scaffolding, but credentials are intentionally not included.

## License

No open-source license has been selected yet.
