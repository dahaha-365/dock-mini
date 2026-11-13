# ADR-021: Bundled HTML content in the Settings footer

- Status: Superseded by ADR-022
- Date: 2026-11-13

## Context

The user wants a customizable-looking area at the bottom of Settings without a border or separate card styling, for copyright, version and similar informational text. The content is maintained by editing source and should ship with the app, not be a runtime user preference.

## Decision

Maintain `DockMini/Resources/SettingsFooter.html` in source and copy it into `Contents/Resources/Settings/SettingsFooter.html` during app packaging. Display it in a transparent `WKWebView` as the final row in the grouped Settings form. Do not show file paths, edit/reveal controls, or a card border in Settings. Disable JavaScript and apply a restrictive content security policy: no network sources, data URLs only for images/fonts, and inline styles permitted. Increase the previous default Settings content height by 1.6x, but cap it to the visible screen area minus window chrome so the title bar and controls remain accessible.

## Alternatives

- Store the content in Application Support with file monitoring and Finder controls: rejected because the user wants the content maintained in source and bundled at build time.
- Permit arbitrary JavaScript or remote content: rejected because it is unnecessary for static informational HTML and introduces network/script execution risks.
- Put the HTML in a bordered Settings section: rejected because the requested content should blend into the window background without a card border.

## Consequences

Content changes require rebuilding and repackaging the app. The bundled footer remains local and static; scripts and remote resources do not work. The footer scrolls with the settings form, which keeps the content reachable without a separate fixed panel. On short screens the requested 1.6x window height is capped to keep the window accessible.
