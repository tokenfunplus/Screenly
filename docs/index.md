---
layout: default
title: Screenly
image: /assets/editor.png
---

[![Screenly](assets/screenly.png) Screenly](./) [Workflow](#workflow){: .workflow } [Cove](#cove){: .cove-link } [Guide](https://github.com/tokenfunplus/Screenly/blob/main/Documentation/Guide.md){: .guide } [GitHub ↗](https://github.com/tokenfunplus/Screenly){: .source } [Auto](?lang=auto){: .locale .auto } [EN](?lang=en){: .locale lang="en" } [Chinese](?lang=zh-Hans){: .locale lang="zh-Hans" } [Japanese](?lang=ja){: .locale lang="ja" }
{: .site-nav }

Open source for macOS
{: .eyebrow }

# Record your screen. *Edit the transcript.*
{: .headline }

Make tutorials and product demos on your Mac. Cut false starts, add captions and export your video with the original recording intact.
{: .intro }

[Download for Mac](https://github.com/tokenfunplus/Screenly/releases/latest) [View source](https://github.com/tokenfunplus/Screenly)
{: .actions }

Screenly 0.3.0 · Apple silicon · macOS 15 or later · MIT license
{: .requirements }

![Screenly editing a design workshop with three suggested cuts highlighted on the timeline](assets/editor.png)
{: .preview }

**Screenly records and edits video. Cove runs the optional AI models on your Mac.** [See how they work together →](#cove)
{: .connection }

## From first take to final cut
{: #workflow }

- **Capture what matters** Choose a display, window or area. Add a camera overlay, pause between steps or retake a section. Keep microphone and system audio on separate tracks.
- **Edit by reading** Connect Cove to find false starts, repeats and filler. Cut a word or restore a whole line. Use the timeline to adjust the cut or return to a saved version.
- **Export your work** Queue a full tutorial and a vertical highlight from one project. Export a captioned MP4, a short looping GIF or a separate SRT file.
{: .steps }


## Explore the Mac app
{: #tour }

[Record](#tour){: .mode-0 } [Style](#tour){: .mode-1 } [Captions](#tour){: .mode-2 } [AI Notes](#tour){: .mode-3 }
{: .tour-tabs }

![Screenly recording controls](assets/tour/capture-en.jpg){: loading="lazy" }
{: .tour-image }

### Choose exactly what viewers see
{: .panel-title }

Select a display, a window or an area at least 64 × 64 points. Check the preview before you start. For an existing clip, drag the movie onto Screenly.
{: .panel-first }

Choose 30 or 60 fps, mark important moments and draw arrows while recording. Stop from the menu bar. Your original movie stays in ~/Movies/Screenly.
{: .panel-next }

## Try a 36-second edit
{: #try }

This example mirrors the highlighted cuts above. Select a line to restore it, then select it again to cut it. The preview duration changes with each choice.
{: .demo-lead }

- [**00:04** *False start* *Let me start that again.*{: .quote }](#try)
- [**00:17** *Repeat* *A curve can change the rhythm.*{: .quote }](#try)
- [**00:27** *Filler* *So, um, yeah.*{: .quote }](#try)
{: .demo-lines }

- **Original** 36.0 s
- **Edited** 29.7 s
- **Removed** 6.3 s
{: .demo-times aria-live="polite" }

Auto cut reviews whole caption lines. To remove a word inside a line, select it in Transcript and check the timing. Each cut affects both sound and picture. Turn off AI cuts to compare the takes.
{: .demo-hint }

## What you can export
{: #formats }

- **MP4** Queue H.264 or HEVC video with mixed audio and visible captions. Choose up to 60 fps and a maximum long edge of 3,840 pixels.
- **GIF** A silent loop for an issue or a short demo. Trim to 30 seconds or less. Up to 720 pixels on the long edge at 10 fps.
- **SRT** A separate subtitle file with timings adjusted to the edited video. Generate and review captions first.
{: .formats }

## How Screenly works with Cove
{: #cove }

Screenly is a standalone, open-source Mac app. You can record, import, trim, remove pauses, style and export without installing Cove or creating an account.
{: .independent }

Cove is a separate Mac AI workspace from the same team, available at hicove.io. Screenly uses the Cove SDK for captions, editing and translation. Install the models in Cove. Voice synthesis, image understanding and word timing require a Cove build that offers the corresponding Desktop apps permissions.
{: .relation }

[Get Cove at hicove.io ↗](https://www.hicove.io/#download) [Explore the Cove SDK ↗](https://github.com/tokenfunplus/cove-sdk#desktop-apps)
{: .cove-links }

- **Install models** Open Cove on this Mac. Under On this Mac, install a transcription model for captions and a chat model for edits and notes.
- **Create a code** In Cove, open Settings → General → Desktop apps. Name the connection Screenly, enable Audio transcription and any other tools you need, then create a code.
- **Connect Screenly** Enter the code in Connect Cove within five minutes. Keep Cove running. A compatible build can dub English, Chinese and Japanese with installed voices. Word timing requires macOS 26 and an installed speech language.
{: .pair }


## What does Cove receive?
{: .privacy-title }

For AI tasks you request, Screenly sends audio, text or sampled screen frames to [Cove](https://www.hicove.io/) on this Mac. Transcription can include trimmed audio. Screen narration reads the original frames before any masks are applied.
{: .privacy }

The local privacy scan applies a strong Gaussian blur to detected sensitive text. Face and manual masks start with solid coverage. You can switch each mask between blur and solid. Scanning can miss details and blur can leave text readable. Check the exported video, audio and subtitles before sharing.
{: .details }

### Where your files go
{: .storage-title }

Recordings stay in ~/Movies/Screenly. Unencrypted projects, history and narration are stored under ~/Library/Application Support/Screenly. Cached transcripts and waveforms live in ~/Library/Caches/Screenly. Removing the app leaves these files in place.
{: .storage }

[Set up local AI →](https://github.com/tokenfunplus/Screenly/blob/main/Documentation/Studio.md#set-up-local-models) [Read about local data →](https://github.com/tokenfunplus/Screenly/blob/main/Documentation/Guide.md#local-data)
{: .links }

[Download Screenly for Mac](https://github.com/tokenfunplus/Screenly/releases/latest)
{: .get-screenly }

[Screenly](./) [Guide](https://github.com/tokenfunplus/Screenly/blob/main/Documentation/Guide.md){: .guide } [Releases](https://github.com/tokenfunplus/Screenly/releases){: .releases } [Contribute](https://github.com/tokenfunplus/Screenly/blob/main/CONTRIBUTING.md){: .contribute } [MIT license](https://github.com/tokenfunplus/Screenly/blob/main/LICENSE){: .license }
{: .site-footer }
