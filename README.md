# Screenly

**A native macOS screen recorder that lets you edit speech from the transcript.**

[Download for Apple silicon](https://github.com/tokenfunplus/Screenly/releases/latest) · [Website](https://tokenfunplus.github.io/Screenly/) · [User guide](Documentation/Guide.md) · [Changelog](CHANGELOG.md) · [Contribute](CONTRIBUTING.md)

[![macOS tests](https://github.com/tokenfunplus/Screenly/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/tokenfunplus/Screenly/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/tokenfunplus/Screenly?color=7054db)](https://github.com/tokenfunplus/Screenly/releases/latest)
[![MIT license](https://img.shields.io/badge/license-MIT-7054db)](LICENSE)

![Screenly editor showing three reversible cuts in a sample design presentation](docs/assets/editor.png)

*Sample project in the SwiftUI editor. The highlighted ranges correspond to the three selected lines in AI Cut.*

Screenly is built for walkthroughs, tutorials and product demos. Record a single take, correct yourself as you go and remove the lines you no longer need. The original movie stays intact. Recording, manual editing and export work independently of Cove.

## New in Screenly 0.3.0

Screenly 0.3.0 adds reversible retakes, camera and microphone controls, a multitrack timeline, word editing, six automatic editing approaches, local narration, privacy masks and queued exports. Select a mask to switch between strong Gaussian blur and solid coverage.

- [Record a demonstration](Documentation/Recording.md) with markers, camera, annotations and separate audio tracks.
- [Edit the transcript and add narration](Documentation/Studio.md) with reviewed Cove suggestions, translation and original voice replacement.
- [Frame, mix and export](Documentation/Rendering.md) with zoom keyframes, reusable styles, speed changes, H.264 or HEVC.

## Installation

The downloadable app requires **macOS 15 or later on Apple silicon**.

1. Open the [latest release](https://github.com/tokenfunplus/Screenly/releases/latest) and download the Arm64 disk image. To verify it, download `SHA256SUMS` into the same folder and run `shasum -a 256 -c SHA256SUMS` there.
2. Open the DMG, drag **Screenly** into **Applications** and launch it from there.
3. Select a source and allow **Screen & System Audio Recording** in System Settings. Reopen Screenly if prompted. Grant microphone access only if you want narration.

You can also open an existing movie with **Command-O** without granting screen capture access. The globe menu switches the interface between English, Simplified Chinese and Japanese. The website follows browser language preferences by default. Choose a language in the site header to override it or select **Auto** to restore detection.

## From recording to export

| Step | In Screenly |
| --- | --- |
| Record | Choose a display, window or rectangular area. Enable system audio, microphone input and cursor effects independently. Stop from the menu bar or with **Shift-Command-Period**. |
| Style | Trim the ends, add a gradient frame, follow clicks with zoom or remove long pauses. |
| Caption | Connect Cove, choose a speech model, generate captions and correct any transcription errors. |
| Review | Run **AI Cut** to flag false starts, repetitions and filler. Uncheck a line to restore it. Compare the edit with the original before exporting. |
| Share | Generate a title, description and chapter notes with Cove. Use **Command-E** to export MP4, a short silent GIF or an SRT file. |

Read the [recording and editing guide](Documentation/Guide.md) for the timeline, keyboard shortcuts, export limits and saved edits.

## Local AI with Cove

Screenly and [Cove](https://www.hicove.io/) are separate Mac apps from TokenFunPlus. [Download Cove](https://www.hicove.io/#download) if you want to run AI features on this Mac. The [Cove SDK](https://github.com/tokenfunplus/cove-sdk#desktop-apps) connects Screenly to a running Cove desktop app on the same Mac. Screenly does not bundle Cove or model weights.

1. In Cove, check that **Settings → General → Desktop apps** is available. Install a transcription model and a local chat model under **On this Mac**.
2. Create a desktop connection with **Audio transcription** enabled. For voice synthesis, image understanding or word timing, choose a Cove build with the corresponding Desktop apps permissions and select them before creating the code. Use **Connect Cove** in Screenly to enter the one-time code.
3. Select the models, generate captions and review the suggested cuts. The spoken language setting is independent of the interface language.

**Editing precision.** AI Cut works on complete caption lines. Studio also supports individual word edits. Plain-text timing is approximate. Regeneration retains only matching speech decisions in Studio. See [how AI edits work](Documentation/Guide.md#use-cove).

## Privacy and storage

- Original recordings go to `~/Movies/Screenly`. Project files under `~/Library/Application Support/Screenly/Projects` contain unencrypted paths, edits, pointer data, captions and notes.
- The original audio, including trimmed sections, can be transcribed by Cove on this Mac. Requested Studio features can also send text, narration lines, OCR labels or sampled source frames to local Cove models. Redactions affect the rendered movie. They leave the source intact.
- System audio can include sounds outside a selected region. Check the audio and captions before sharing. Removing the app leaves local files in place.

See [local data](Documentation/Guide.md#local-data) and the [security policy](SECURITY.md).

## Build from source

Use a Mac with Swift 6 and the macOS 15.2 SDK or newer. The first build fetches the pinned Swift package.

```sh
git clone https://github.com/tokenfunplus/Screenly.git
cd Screenly
make check
make run
```

The local app is built in `dist/Screenly.app`. See [Contributing](CONTRIBUTING.md) for the project layout, test suite and SDK development, or the [release guide](Documentation/Release.md) for signing and notarization.

## License

Screenly is distributed under the [MIT license](LICENSE). The [third-party notices](ThirdPartyNotices.md) include the Cove SDK license.
