# Working on Screenly

## Product and interface

- Build the macOS interface with SwiftUI and AppKit. Do not use raw HTML elements, browser controls or a web view for the app UI. Use Markdown and the site theme for public pages. Do not use native HTML elements or inline event handlers for the website UI. The theme head hook loads local scripts for language selection and the product tour.
- Use English for source, identifiers, comments, diagnostics, commits, documentation and site copy. Keep English localization keys. Preserve user text and the English, Simplified Chinese and Japanese interfaces. Encode translated values as Unicode escapes in Apple strings files.
- Prefer the existing controls and design tokens. Preserve keyboard navigation, accessibility labels, sufficient contrast and the ability to review or undo AI cuts.

## Code and data

- Keep views and application state in `Sources/Screenly`. Keep capture, audio, the timeline, export, persistence and the Cove SDK boundary in `Sources/ScreenlyCore`.
- Treat source media as read-only. Use source time for selection and edited time for playback, chapters and export. Exercise both paths when changing timeline calculations.
- Keep local AI optional. Use the pinned Cove SDK. Never log or persist pairing codes, grants, prompts or audio in diagnostics. Never commit recordings, project data, machine paths, signing credentials or build products.
- Use generated fixtures in tests and public illustrations. Ask before recording real content, publishing changes, merging, signing or submitting builds for notarization.

## Before handoff

- Read [CONTRIBUTING.md](CONTRIBUTING.md) and run `make check` and `make app` on macOS for app changes. Add regression tests for behavior changes.
- Check the public page at narrow and wide widths after changing the site. Verify browser language detection, manual selection, fallback English and download links. Keep the installation instructions, version, release notes and requirements consistent.
- Report what you tested and any missing coverage. Follow the [release guide](Documentation/Release.md) for authorized releases.
