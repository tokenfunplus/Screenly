# Screenly

**Turn one Mac recording into a video tutorial, an illustrated guide and a clickable demo.**

[Download for Apple silicon](https://github.com/tokenfunplus/Screenly/releases/latest) · [Tutorial formats](https://tokenfunplus.github.io/Screenly/#guides) · [Interactive tour](https://tokenfunplus.github.io/Screenly/#tour) · [User guide](Documentation/Guide.md) · [Release notes](CHANGELOG.md) · [Contribute](CONTRIBUTING.md)

[![macOS tests](https://github.com/tokenfunplus/Screenly/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/tokenfunplus/Screenly/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/tokenfunplus/Screenly?color=7054db)](https://github.com/tokenfunplus/Screenly/releases/latest)
[![MIT license](https://img.shields.io/badge/license-MIT-7054db)](LICENSE)

Screenly is a native, open-source macOS recorder built with SwiftUI and AppKit. Record a workflow once, then use the same steps to edit the video, capture annotated screenshots and link them into a walkthrough. Your original movie stays intact. [Cove](https://www.hicove.io/) adds optional on-device transcription, editing, translation and voice synthesis.

![Screenly 0.6.0 with tutorial steps, a video timeline and the style inspector](docs/assets/editor.png)

## New in 0.6.0

After recording, choose an output. Switch views in the editor to make the other two. An existing movie opens in the video editor.

| Output | Editing tools | What to share |
| --- | --- | --- |
| [Video tutorial](Documentation/Rendering.md) | Trim speech, rearrange clips, smooth cursor motion and add captions or narration. | MP4, a short GIF or SRT subtitles |
| [Illustrated guide](Documentation/Guides.md#build-a-draft) | Choose a frame for each step, adjust the crop, then add a number, callout or arrow. | A PDF or a Markdown folder with PNG images |
| [Interactive demo](Documentation/Guides.md#design-a-clickable-walkthrough) | Link controls in a screenshot to other steps. Test branches, backtracking and automatic playback. | A standalone SVG that runs offline in a browser |

![A clickable demo with one hotspot for the next step and another to skip ahead](docs/assets/demo.png)

### Make a tutorial from a silent recording

1. Choose **New recording**. [Check the source and devices](Documentation/Recording.md). Leave cursor effects on to capture clicks, or place markers as you go.
2. Choose **Illustrated guide**. Screenly suggests up to 40 steps from recorded actions. For imported movies it can use captions or sampled frames. With Cove, [Auto tutorial](Documentation/Studio.md#build-a-tutorial-from-screen-actions) can draft instructions, subtitles and camera moves and add a compatible voice.
3. Adjust each screenshot and review the text. Use **Sync to video** to turn revised instructions into captions or a fresh voice track. Check the full pictures for details outside the video crop.
4. Select **Interactive demo** and add a branch. For example, link the first screenshot to the last step so experienced viewers can skip setup. Test both paths, then press **Command-E**. Open the exported SVG directly in a browser that permits scripts. Static image viewers can show only the first step.
5. Use [Versions](Documentation/Studio.md#voice-and-translation) to compare instructions and export each language to its own folder. Captions, guides, narration and timing can differ across editions. The recording, masks and branding are shared.

### Keep a tutorial up to date

Use **Home** (Command-1) to find a project by tag, note, transcript or step. Press **Command-K** to find a tool. [Replace a step or assemble clips](Documentation/Projects.md#assemble-clips) to update one part of a walkthrough. Check affected captions, hotspots, masks and translations before publishing the new version.

[Pack project](Documentation/Projects.md#move-or-back-up-a-project) creates a portable, unencrypted folder containing the **unedited source** and linked media. Keep it private. Back up before opening a project in an older version, which can discard newer fields on save.

## Video editing and delivery

| Task | Where to find it |
| --- | --- |
| Follow an email address as the page scrolls | [Studio AI → Privacy](Documentation/Studio.md#check-and-deliver) tracks detected text and faces. Switch an individual region between strong Gaussian blur and solid coverage. |
| Check what viewers will see and hear | [Export → Privacy review](Documentation/Studio.md#check-and-deliver) lists timestamped matches in the picture, captions and overlays. With Cove, check the final audio mix including replacement narration. |
| Direct attention to a control | [Studio AI → Edit → Smart camera](Documentation/Rendering.md#direct-the-camera) builds editable zoom keyframes from clicks, focus and visual changes. Cove can use captions to select actions and hold times. |
| Keep names consistent | [Captions → Terms and pronunciation](Documentation/Studio.md#terms-and-pronunciation) saves project spellings, recognition variants and separate readings for Cove narration. |
| Listen to a single edit | [AI Cut → Compare this cut](Documentation/Studio.md#edit-text-and-timing) plays the surrounding speech before and after a suggested removal. Restore the line if the transition sounds abrupt. |
| Catch playback issues | [Quality check](Documentation/Studio.md#check-and-deliver) flags possible black frames, long silence and subtitle conflicts. Jump to a finding to inspect it. |
| Deliver several versions | [Export → Export for platforms](Documentation/Rendering.md#export-one-or-more-versions) saves selected MP4s and optional SRT files in a new folder. |

![The same test recording exported as a landscape YouTube video, a vertical Short and a 3:4 Xiaohongshu video](docs/assets/platforms.png)

YouTube **16:9** and Xiaohongshu **3:4** keep the full edit. YouTube Shorts **9:16** selects up to 60 seconds around clicks and markers, starting at the beginning when no actions were recorded. Tall exports of wide screens pair an overview with a close-up. Both views use the masked picture. Screenly saves files locally and leaves publishing to you.

## Installation

The downloadable app requires **macOS 15 or later on Apple silicon**. Choose English, Simplified Chinese or Japanese in **Settings → Language**. **Appearance** follows macOS or uses a fixed light or dark theme.

1. Download the Arm64 DMG and `SHA256SUMS` from the [latest release](https://github.com/tokenfunplus/Screenly/releases/latest). To verify the download, run `shasum -a 256 -c SHA256SUMS` in that folder.
2. Open the DMG, drag **Screenly** into **Applications** and launch it.
3. Choose **New recording**, select a source and allow **Screen & System Audio Recording** in System Settings. Reopen Screenly if prompted. Only enable the microphone or camera when you need them.

Use **Command-O** to open an existing movie without granting screen recording permission. Earlier versions may display a tracked mask as a static one.

## Make your first video

1. **[Record](Documentation/Recording.md)** a display, window or area. Capture microphone and system audio separately. Add markers or draw on screen. Press **Shift-Command-Period** to stop when Screenly is active.
2. Choose **Video tutorial** and [edit the timeline](Documentation/Studio.md). Trim the ends, split at the playhead or remove long pauses. With Cove, generate captions and review suggested speech cuts. AI Cut works on complete lines. Use **Transcript** for word edits. Plain transcription uses estimated word times.
3. **[Review](Documentation/Studio.md#check-and-deliver)** the picture, subtitles and mix. Check scrolling, transitions and camera footage manually. Detection can miss details and blur can leave text readable. Use solid coverage for secrets.
4. **[Export](Documentation/Rendering.md)** with **Command-E**. Choose H.264 or HEVC video, a short silent GIF or timed SRT subtitles. [Run the export queue](Documentation/Rendering.md#run-the-export-queue) in the background. Pending jobs survive a restart. Choose **Run queue** to resume.

## Local AI with Cove

Screenly and [Cove](https://www.hicove.io/) are separate Mac apps from TokenFunPlus. Screenly includes the [Cove SDK](https://github.com/tokenfunplus/cove-sdk#desktop-apps). Cove manages the models and runs them locally. Recording, manual edits, motion analysis, visual privacy scanning and export work without Cove.

1. [Install Cove](https://www.hicove.io/#download) and open **On this Mac**. Start with a transcription model for captions and a chat model for editing.
2. In **Settings → General → Desktop apps**, create a connection with **Audio transcription** enabled. Check that this menu offers the permissions you need. Speech synthesis, image understanding and word timing require a compatible Cove build. A chat model alone can rewrite or translate guide text.
3. Enter the one-time code in **Connect Cove** and choose the installed models. Word timing also requires macOS 26 and an installed speech language.

See the [permission and model guide](Documentation/Studio.md#set-up-local-models) for individual tools and inputs.

## Privacy and storage

- Originals are saved in `~/Movies/Screenly`. Unencrypted project data, history and generated narration are under `~/Library/Application Support/Screenly`. Removing the app leaves these files in place.
- Auto tutorial uses protected screenshots or text extracted from them. Transcription can include trimmed source audio. Screen narration reads original frames before masking. The optional audio privacy check uses the edited mix. System audio can include sounds outside the selected area.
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
