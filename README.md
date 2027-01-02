# Screenly

**Turn one Mac screen recording into a video tutorial and a step-by-step guide.**

[Download for Apple silicon](https://github.com/tokenfunplus/Screenly/releases/latest) · [Illustrated guides](https://tokenfunplus.github.io/Screenly/#guides) · [Interactive tour](https://tokenfunplus.github.io/Screenly/#tour) · [User guide](Documentation/Guide.md) · [Release notes](CHANGELOG.md) · [Contribute](CONTRIBUTING.md)

[![macOS tests](https://github.com/tokenfunplus/Screenly/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/tokenfunplus/Screenly/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/tokenfunplus/Screenly?color=7054db)](https://github.com/tokenfunplus/Screenly/releases/latest)
[![MIT license](https://img.shields.io/badge/license-MIT-7054db)](LICENSE)

Screenly is a native SwiftUI and AppKit recorder for tutorials, product demos and bug reports. Pause, retake a step or keep talking through a mistake. You can trim the recording, edit the timeline, mask private details and export locally. Connect [Cove](https://www.hicove.io/) on the same Mac for transcription, suggested cuts and narration. The original movie stays intact.

![Screenly editor with three suggested cuts highlighted on a sample presentation timeline](docs/assets/editor.png)

*Try [the interactive speech edit](https://tokenfunplus.github.io/Screenly/#try). Restore a line and watch the duration change.*

## New in 0.5.0

When you stop recording, choose **Video tutorial** or **Illustrated guide**. Switch from the toolbar to make both from the same project. Open an existing movie to start in the video editor.

| Output | What you can edit | What you can share |
| --- | --- | --- |
| [Video tutorial](Documentation/Rendering.md) | Trim pauses, review speech cuts, add captions and direct the camera. | MP4, a short GIF or SRT subtitles |
| [Illustrated guide](Documentation/Guide.md#illustrated-guides) | Pick a frame for each step, mark the control, rewrite instructions and reorder steps. | A PDF or a Markdown folder with a README and PNG images |

![Screenly guide editor with three steps and a marker on the Choose window button](docs/assets/guide.png)

### Make your first illustrated guide

1. **Record the actions.** Leave Cursor effects on for clicks or place markers as you go. Screenly suggests up to 40 steps from actions, markers, timeline splits and Command shortcuts. For movies without those signals, it uses visible captions or samples the edited footage.
2. **Review the draft.** Try moving the screenshot slider back just before a menu closes. Click the picture to point at the command. The local text scan can identify button labels. With Cove you can also write instructions from screenshots or translate a draft into English, Simplified Chinese or Japanese.
3. **Check each picture and press Command-E.** Guide images use the full recorded frame, including areas outside the video crop. Screenly reapplies masks and scans for sensitive text. Check for misses and use solid masks for secrets. Export each language before translating again.

Keep a backup before editing in an earlier version of Screenly. Saving there can discard guide edits.

## Video editing and delivery

| Task | Where to find it |
| --- | --- |
| Follow an email address as the page scrolls | [Studio AI → Privacy](Documentation/Studio.md#check-and-deliver) tracks detected text and faces. Switch an individual region between strong Gaussian blur and solid coverage. |
| Check what viewers will see and hear | [Export → Privacy review](Documentation/Studio.md#check-and-deliver) lists timestamped matches in the picture, captions and overlays. With Cove, check the final audio mix including replacement narration. |
| Direct attention to a control | [Studio AI → Edit → Smart camera](Documentation/Rendering.md#direct-the-camera) builds editable zoom keyframes from clicks, focus and visual changes. Cove can use captions to select actions and hold times. |
| Keep names consistent | [Captions → Terms and pronunciation](Documentation/Studio.md#terms-and-pronunciation) saves project spellings, recognition variants and separate readings for Cove narration. |
| Listen to a single edit | [AI Cut → Compare this cut](Documentation/Studio.md#edit-text-and-timing) plays the surrounding speech before and after a suggested removal. Restore the line if the transition sounds abrupt. |
| Deliver several versions | [Export → Export for platforms](Documentation/Rendering.md#export-one-or-more-versions) saves selected MP4s and optional SRT files in a new folder. |

![The same test recording exported as a landscape YouTube video, a vertical Short and a 3:4 Xiaohongshu video](docs/assets/platforms.png)

YouTube **16:9** and Xiaohongshu **3:4** keep the full edit. YouTube Shorts **9:16** selects up to 60 seconds around clicks and markers, starting at the beginning when no actions were recorded. Tall exports of wide screens pair an overview with a close-up. Both views use the masked picture. Screenly saves files locally and leaves publishing to you.

## Installation

The downloadable app requires **macOS 15 or later on Apple silicon**. The English, Simplified Chinese and Japanese interfaces are available from the globe menu.

1. Download the Arm64 DMG and `SHA256SUMS` from the [latest release](https://github.com/tokenfunplus/Screenly/releases/latest). To verify the download, run `shasum -a 256 -c SHA256SUMS` in that folder.
2. Open the DMG, drag **Screenly** into **Applications** and launch it.
3. Select a source and allow **Screen & System Audio Recording** in System Settings. Reopen Screenly if prompted. Only enable the microphone or camera when you need them.

Use **Command-O** to open an existing movie without granting screen recording permission. Earlier versions may display a tracked mask as a static one.

## Make your first video

1. **[Record](Documentation/Recording.md)** a display, window or area. Capture microphone and system audio separately. Add markers or draw on screen. Press **Shift-Command-Period** to stop when Screenly is active.
2. Choose **Video tutorial** and [edit the timeline](Documentation/Studio.md). Trim the ends, split at the playhead or remove long pauses. With Cove, generate captions and review suggested speech cuts. AI Cut works on complete lines. Use **Transcript** for word edits. Plain transcription uses estimated word times.
3. **[Review](Documentation/Studio.md#check-and-deliver)** the picture, subtitles and mix. Check scrolling, transitions and camera footage manually. Detection can miss details and blur can leave text readable. Use solid coverage for secrets.
4. **[Export](Documentation/Rendering.md)** with **Command-E**. Choose H.264 or HEVC video, a short silent GIF or timed SRT subtitles. You can queue versions or create a platform batch.

## Local AI with Cove

Screenly and [Cove](https://www.hicove.io/) are separate Mac apps from TokenFunPlus. Screenly includes the [Cove SDK](https://github.com/tokenfunplus/cove-sdk#desktop-apps). Cove manages the models and runs them locally. Recording, manual edits, motion analysis, visual privacy scanning and export work without Cove.

1. [Install Cove](https://www.hicove.io/#download) and open **On this Mac**. Start with a transcription model for captions and a chat model for editing.
2. In **Settings → General → Desktop apps**, create a connection with **Audio transcription** enabled. Check that this menu offers the permissions you need. Speech synthesis, image understanding and word timing require a compatible Cove build. A chat model alone can rewrite or translate guide text.
3. Enter the one-time code in **Connect Cove** and choose the installed models. Word timing also requires macOS 26 and an installed speech language.

See the [permission and model guide](Documentation/Studio.md#set-up-local-models) for individual tools and inputs.

## Privacy and storage

- Originals are saved in `~/Movies/Screenly`. Unencrypted project data, history and generated narration are under `~/Library/Application Support/Screenly`. Removing the app leaves these files in place.
- Transcription can include trimmed source audio. Screen narration reads original frames before masking. The optional audio privacy check uses the edited mix. System audio can include sounds outside the selected area.
- Masks affect the rendered picture. Review captions and audio separately. Queued exports keep a snapshot of earlier edits, so requeue them after changing privacy settings.

Read about [local data](Documentation/Guide.md#local-data) and the [security policy](SECURITY.md).

## Build from source

Use Swift 6 and the macOS 15.2 SDK or newer. The first build fetches the pinned Swift package.

```sh
git clone https://github.com/tokenfunplus/Screenly.git
cd Screenly
make check
make run
```

The app is built in `dist/Screenly.app`. See [Contributing](CONTRIBUTING.md) for the project layout, test suite and SDK development, or the [release guide](Documentation/Release.md) for signing and notarization.

## License

Screenly is distributed under the [MIT license](LICENSE). The [third-party notices](ThirdPartyNotices.md) include the Cove SDK license.
