# Contributing to Screenly

Small fixes, reproducible bug reports and documentation improvements are welcome. Open a feature issue before a large change so maintainers can discuss the workflow with you.

## Set up a development build

Use macOS 15 or later and a Swift 6 toolchain with the macOS 15.2 SDK or newer. Select Xcode as your active developer directory. The first build fetches the pinned [Cove SDK](https://github.com/tokenfunplus/cove-sdk).

```sh
git clone https://github.com/tokenfunplus/Screenly.git
cd Screenly
make check
make app
open dist/Screenly.app
```

Open `Package.swift` in Xcode to work on the Swift sources. For permission tests, open the packaged app. The local build has an ad hoc signature. After rebuilding, macOS may need a new grant. Quit Screenly, remove its old entry under **Privacy & Security** in System Settings and add the current app if capture still fails.

For SDK development only, set `SCREENLY_SDK_PATH` to the absolute path of a local checkout. Unset it and verify the committed lockfile before sending a patch. You do not need Cove installed to build or run automated tests.

## Where to make a change

| Location | Responsibility |
| --- | --- |
| `Sources/Screenly` | SwiftUI screens, AppKit integration, recorder lifecycle and editor state |
| `Sources/ScreenlyCore` | Capture, audio analysis, edits, rendering, projects, local models and localization |
| `Resources` | App strings and permission descriptions |
| `Tests/ScreenlyTests` | Synthetic fixtures, regression tests and export checks |
| `Scripts` | Icon generation, packaging and distribution |
| `docs` | GitHub Pages source, built from Markdown and Sass on main |

Use English for repository text. Keep interface strings in sync across all three languages. Use Apple's four-digit `\UXXXX` escapes for translated text in strings files, and Swift `\u{XXXX}` escapes for test fixtures. Inspect the decoded values locally with `plutil -convert json -o - Resources/ja.lproj/Localizable.strings`. Preserve all format placeholders and line breaks.

## Send a pull request

1. Create a branch from the current `main`. Keep the patch focused and include a regression test when fixing a bug.
2. Follow `.swift-format`. Format changed Swift files with `xcrun swift-format format -i` followed by the paths.
3. Run `make check` and `make app`. The tests require a macOS session with native media services and Core Image. They generate their own audio and video and never capture the desktop or microphone.
4. For UI, recording or AI changes, try the affected workflow on a Mac. Use content you can share. Record macOS and Xcode versions, capture mode, model names if relevant and any untested cases in the PR.
5. Review the staged diff for local paths, codes, transcripts, media, credentials and generated files. Update the user guide and changelog for visible changes.

For the website, run `bundle install` and `bundle exec jekyll serve` from `docs` with a current Ruby and Bundler. Check the printed local address, download links, small screens, keyboard focus and reduced motion. Write interface elements in Markdown. The theme head hook loads local scripts. Keep the translated strings in `docs/assets/language.js` and `docs/assets/tour.js` escaped. Check English, Simplified Chinese, Japanese and fallback behavior with browser language preferences and the manual language links. Do not add tracking scripts or third-party fonts.

By submitting a contribution, you agree that it can be distributed under the project's [MIT license](LICENSE).
