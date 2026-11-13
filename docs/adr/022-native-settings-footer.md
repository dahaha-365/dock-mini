# ADR-022: Native Settings footer

- Status: Accepted
- Date: 2026-11-13
- Supersedes: ADR-021

## Context

The HTML Settings footer creates a `WKWebView` solely to display static copyright and version information. The web view's memory overhead is not justified for this content.

## Decision

Replace the HTML footer with a native SwiftUI view in the Settings form's scrolling area. Center the Dock Mini application icon above the current copyright year and version read from `CFBundleShortVersionString`. When the bundle has no short version (as in the current project configuration), display `Development` rather than inventing a release version. Remove the HTML resource, WebKit linkage, and packaging copy step.

## Alternatives

- Keep a WebKit view for editable HTML: rejected because static informational text does not need WebKit and the user requested lower memory use.
- Hard-code a release version in the UI or Info.plist: rejected because the repository has no version tag or configured release version.

## Consequences

The footer uses native controls, follows the selected interface language for its version label, and scrolls with the Settings form. It requires no extra framework or permission and loads no web content. A release version must be configured in the app bundle before the footer can show a numeric release version.
