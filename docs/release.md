# Build, Signing and Release

## Local development

```bash
swift build
./scripts/test.sh
./scripts/package-app.sh
```

### Keep macOS privacy grants across rebuilds

The packaging script automatically selects the valid `Dock Mini Local Signing` identity when present. Otherwise it falls back to ad-hoc signing (`-`). Override selection with `CODE_SIGN_IDENTITY`; for example, set it to `-` to explicitly request ad-hoc signing or to another identity's exact name. An ad-hoc signature has no stable certificate identity and its code hash changes when the executable is rebuilt, so macOS may consider the rebuilt app a different TCC client. This cannot be repaired by changing Dock Mini's permission-request code.

For persistent local authorization, install and use the same Apple Development (or another stable code-signing) identity for every package:

```bash
security find-identity -v -p codesigning
CODE_SIGN_IDENTITY="Apple Development: Your Name (TEAMID)" ./scripts/package-app.sh
```

The local certificate installed for this project is selected automatically. Confirm the available identity name with `security find-identity -v -p codesigning`; set `CODE_SIGN_IDENTITY` to override auto-detection. Keep `CFBundleIdentifier` as `com.dockmini.app`, launch only the resulting `dist/Dock Mini.app`, and do not grant permissions to `swift run` or a different copy of the app. Verify the packaged identity with:

```bash
codesign -dv --verbose=4 "dist/Dock Mini.app" 2>&1 | rg 'Identifier|Authority|TeamIdentifier|CDHash|Signature'
```

`Authority` and `TeamIdentifier` should identify the expected signer; `Signature=adhoc` means the package fell back to an unstable ad-hoc signature. The self-signed `Dock Mini Local Signing` certificate is for local development only and is not an Apple Developer ID certificate for notarization/distribution. Once the app is signed consistently, grant permissions to that bundle once. Reauthorize only if the signing identity, bundle identifier, or installed app identity changes. Do not edit the TCC database or attempt to transfer grants manually.

If Dock Mini is absent from Input Monitoring, open that privacy pane, click `+`, and add `dist/Dock Mini.app`; do not add the SwiftPM executable. A stable local code-signing identity helps macOS associate grants with rebuilt copies, but does not guarantee that macOS automatically adds the app to the list.

## GitHub Actions

The repository includes three workflows:

- `.github/workflows/macos-ci.yml` builds arm64 and runs the test suite on pushes to `main`/`master`, pull requests and manual dispatch. The macOS workflows run on the arm64 `macos-26` runner because the Liquid Glass APIs need the macOS 26 SDK.
- `.github/workflows/docs-deploy.yml` generates `docs/website` and deploys it to GitHub Pages on pushes that touch `docs/`. Enable Pages in the repository settings with **Source: GitHub Actions**. For project sites the base path defaults to `/<repository-name>/`; override the repository variable `NUXT_APP_BASE_URL` (for example `/`) only when using a custom domain or a user/organization site.
- `.github/workflows/macos-dmg.yml` runs the tests, builds an arm64 DMG with `./scripts/package-dmg.sh`, uploads `DockMini.dmg` plus its SHA-256 checksum as a workflow artifact, and publishes a GitHub Release with those files after every successful build. On a `v*` tag push the release uses the tag name; on `main`/`master` pushes and manual dispatch it uses `v<CFBundleShortVersionString>` from `DockMini/Resources/Info.plist`. An existing release for the same tag has its assets replaced. Bump `CFBundleShortVersionString` to publish a new version. The CI build falls back to ad-hoc signing; configure Developer ID signing and notarization separately as described below.

Build the DMG locally with:

```bash
./scripts/package-dmg.sh
```

The script packages `dist/Dock Mini.app`, creates a compressed `dist/DockMini.dmg` with an Applications shortcut, and writes `dist/DockMini.dmg.sha256`.

## Signing

For distribution, configure:
- Developer ID Application certificate;
- hardened runtime;
- appropriate entitlements only when required by the final implementation;
- stable bundle identifier `com.dockmini.app`.

Do not add broad entitlements speculatively. Accessibility and Screen Recording are governed by macOS privacy controls and are not granted by adding an entitlement.

## Notarization

Use `notarytool` with credentials stored in GitHub Actions secrets or a local Keychain profile. Never commit certificates, API keys, profiles or credentials.

## Release checklist

- [ ] Build arm64 on a supported macOS runner.
- [ ] Run unit tests.
- [ ] Verify app bundle Info.plist and deployment target.
- [ ] Sign with Developer ID.
- [ ] Notarize and staple.
- [ ] Test install and first-launch permission flow on a clean Apple Silicon Mac.
- [ ] Publish checksums and release notes.
