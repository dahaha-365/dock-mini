# Dock Mini

Dock Mini is a native, Apple-Silicon-only macOS menu-bar utility. It runs as a single instance, and its floating panel reveals from a selected screen edge and retracts after a configurable delay; it can pin foreign windows and request exact-window activation.

> P0/P1 provide the native app shell and edge reveal. Dock Mini checks existing permissions at launch and starts P2 drag-to-pin only when authorized; permission requests are user-initiated in Settings, and macOS may direct users to System Settings instead of showing a prompt. P3 implements on-demand ScreenCaptureKit previews; cross-process capture and permission behavior still need physical-device verification.

## Product goals

- Dock to the left, right, or bottom edge of a display.
- Stay above ordinary windows, reveal on pointer entry, and retract when idle.
- Accept a dragged external window and pin that *window instance* (not merely its app).
- Show a per-window app icon and ordinal badge when an app has multiple pinned windows.
- Show an on-demand preview of the exact pinned window on hover.
- Default to a still screenshot captured when a window is pinned; live preview remains an optional setting.
- Activate the exact pinned window on click.
- Remove entries when their windows close or their owning process exits.
- Follow a pinned window again when its application is started again, and let the user choose a window when the application shows several of them.
- Allow the dock dimensions and behavior to be configured.
- Move the panel to a preferred screen edge, resize it directly, reorder window items and choose title/preview presentation.
- Add the previously active app window and remove pins from the native menu-bar menu.
- Choose the Dock Mini interface language in Settings: Simplified Chinese, Traditional Chinese, US English, French, German, Spanish, Japanese or Korean.
- Record a global keyboard shortcut (default `⌃⌘P`) to pin the active app window, disable it, and choose automatic or manual preview-panel height.

## Requirements

- macOS 13.0 or later (initial deployment target; verify APIs with the selected Xcode SDK).
- Apple Silicon (`arm64`) only.
- Xcode with a current macOS SDK and Swift 5.9+.
- Optional website tooling: Node.js 22+ and pnpm 10+.

## Build the macOS app

```bash
swift build
./scripts/test.sh
swift run
```

`scripts/test.sh` selects an installed full Xcode toolchain for XCTest when the active developer directory is Command Line Tools, whose SDK may not include the XCTest framework.

The Swift Package executable is useful for development. For a distributable `.app`, use:

```bash
./scripts/package-app.sh
```

The script automatically uses the `Dock Mini Local Signing` identity when it is installed, otherwise it falls back to ad-hoc signing. Override identity selection with `CODE_SIGN_IDENTITY`; use the same identity and packaged app path when testing macOS privacy permissions. Ad-hoc signatures may cause macOS to forget grants after rebuilds. See `docs/release.md` for details. Signing and notarization for distribution remain separate release steps.

The app icon source artwork is in `DockMini/Resources/Sources/DockMini-AppIcon.svg`; `DockMini.icns` is included in packaged app bundles. The menu-bar template icon is in `DockMini/Resources/MenuBar/`. Only one Dock Mini process may run at a time; a second launch exits without opening another panel or menu-bar item.

## Agent entry point

Before changing code, read these files in order:

1. [`AGENTS.md`](AGENTS.md) — mandatory workflow and engineering rules.
2. [`docs/product-requirements.md`](docs/product-requirements.md) — product behavior and acceptance criteria.
3. [`docs/architecture.md`](docs/architecture.md) — module boundaries and system API strategy.
4. [`docs/implementation-status.md`](docs/implementation-status.md) — implemented vs. planned capabilities.
5. [`docs/permissions.md`](docs/permissions.md) — privacy and permission requirements.
6. [`docs/adr/`](docs/adr/) — architectural decisions.

Do not claim that a capability is implemented merely because a protocol or placeholder exists.

## Repository layout

```text
DockMini/                 Swift macOS app source
Tests/                    Swift package tests
docs/                     Product, architecture, permissions, release and website docs
docs/website/             Nuxt UI landing page
scripts/                  Local build and packaging helpers
.github/workflows/        CI, release and Pages deployment
```

## Security and privacy

Dock Mini observes and controls windows belonging to other processes. Accessibility and screen-capture access are sensitive macOS permissions. Request them only when the related feature is first used, explain why they are needed, and never transmit captured window content. Optional saved entries contain only a bundle identifier, display label, and creation date; they do not include titles, runtime IDs, or screenshots. See [`docs/permissions.md`](docs/permissions.md).

## Current status

P0–P6 provide the native app shell, window pinning/activation/previews, draggable edge-snapping/resizing, optional pin persistence, menu-bar add/remove actions, native menu highlighting and configurable global pin shortcuts. A pinned entry follows the window of an application that is started again when that window is unambiguous, and the user chooses a window when the application shows several. The interface supports Simplified/Traditional Chinese, US English, French, German, Spanish, Japanese and Korean. Preview height can follow image aspect ratio or be set manually. Cross-process behavior and permissions still need physical Apple Silicon verification. Pin-time stills are memory-only and require macOS 14+. See `docs/manual-tests/` and `docs/implementation-status.md` for current acceptance state.

## License

Dock Mini is licensed under the GNU Affero General Public License v3.0 (AGPL-3.0). See [`LICENSE`](LICENSE) for the full license text.
