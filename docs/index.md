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

Apple silicon · macOS 15 or later · MIT license
{: .requirements }

![Screenly editing a design workshop with three suggested cuts highlighted on the timeline](assets/editor.png)
{: .preview }

**Screenly records and edits video. Cove runs the optional AI models on your Mac.** [See how they work together →](#cove)
{: .connection }

## From first take to final cut
{: #workflow }

- **Capture what matters** Pick a display, window or area. Record your voice and system audio separately or together. Use click highlights to guide the viewer.
- **Edit by reading** Connect Cove to generate captions and find retakes, repeats and filler. Restore any line with a click. The timeline follows your choices.
- **Export your work** Save a captioned MP4, a short looping GIF or an SRT file. Copy a description and chapters timed to the finished edit.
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

Turn on system audio, microphone narration or both. Use the menu bar timer to stop. The original H.264 movie stays in ~/Movies/Screenly.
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

In the app, Auto cut classifies whole caption lines. Screenly applies the matching audio and video cuts to the preview. A mistake inside a retained line cannot be removed separately. Disable AI cuts to compare with the original.
{: .demo-hint }

## What you can export
{: #formats }

- **MP4** A video with recorded sound and any visible captions burned in. Up to 30 fps and 3,840 pixels on the long edge.
- **GIF** A silent loop for an issue or a short demo. Trim to 30 seconds or less. Up to 720 pixels on the long edge at 10 fps.
- **SRT** A separate subtitle file with timings adjusted to the edited video. Generate and review captions first.
{: .formats }

## How Screenly works with Cove
{: #cove }

Screenly is a standalone, open-source Mac app. You can record, import, trim, remove pauses, style and export without installing Cove or creating an account.
{: .independent }

Cove is a separate AI workspace for Mac from the same team. Get it at hicove.io. Screenly connects to the running Cove app through the Cove SDK for transcription, AI Cut and AI Notes. Models are installed in Cove and are not included in the Screenly download.
{: .relation }

[Get Cove at hicove.io ↗](https://www.hicove.io/#download) [Explore the Cove SDK ↗](https://github.com/tokenfunplus/cove-sdk#desktop-apps)
{: .cove-links }

- **Install models** Open Cove on this Mac. Under On this Mac, install a transcription model for captions and a chat model for edits and notes.
- **Create a code** Open Settings → General → Desktop apps in Cove. Name the connection Screenly, enable Audio transcription and create a one-time code.
- **Connect Screenly** Choose Connect Cove in Screenly, enter the code within five minutes and select the two models. Keep Cove running. Revoke the connection in Cove at any time.
{: .pair }


## What stays on your Mac?
{: .privacy-title }

Record, trim and export without an account. Optional AI features use [Cove](https://www.hicove.io/) and models installed on the same Mac. Screenly sends audio and transcript text to the local service. Video frames stay in Screenly.
{: .privacy }

Cove needs a build with Desktop apps support. Transcription includes audio from trimmed sections. AI Cut works on whole caption lines, so review each cut before sharing.
{: .details }

### Where your files go
{: .storage-title }

Originals stay in ~/Movies/Screenly. Screenly saves project metadata, captions, click coordinates and notes as unencrypted JSON under ~/Library/Application Support/Screenly/Projects. Deleting the app leaves these files on your Mac.
{: .storage }

[Set up local AI →](https://github.com/tokenfunplus/Screenly/blob/main/Documentation/Guide.md#use-cove) [Read about local data →](https://github.com/tokenfunplus/Screenly/blob/main/Documentation/Guide.md#local-data)
{: .links }

[Download Screenly for Mac](https://github.com/tokenfunplus/Screenly/releases/latest)
{: .get-screenly }

[Screenly](./) [Guide](https://github.com/tokenfunplus/Screenly/blob/main/Documentation/Guide.md){: .guide } [Releases](https://github.com/tokenfunplus/Screenly/releases){: .releases } [Contribute](https://github.com/tokenfunplus/Screenly/blob/main/CONTRIBUTING.md){: .contribute } [MIT license](https://github.com/tokenfunplus/Screenly/blob/main/LICENSE){: .license }
{: .site-footer }
