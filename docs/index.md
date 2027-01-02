---
layout: default
title: Screenly
image: /assets/editor.png
---

[![Screenly](assets/screenly.png) Screenly](./) [Workflow](#workflow){: .workflow } [Cove](#cove){: .cove-link } [Guide](https://github.com/tokenfunplus/Screenly/blob/main/Documentation/Guide.md){: .guide } [GitHub ↗](https://github.com/tokenfunplus/Screenly){: .source } [Auto](?lang=auto){: .locale .auto } [EN](?lang=en){: .locale lang="en" } [Chinese](?lang=zh-Hans){: .locale lang="zh-Hans" } [Japanese](?lang=ja){: .locale lang="ja" }
{: .site-nav }

Open source for macOS
{: .eyebrow }

# Record once. *Teach three ways.*
{: .headline }

Turn a Mac screen recording into a narrated video, an illustrated guide and a clickable demo. Edit all three in one project.
{: .intro }

[Download for Mac](https://github.com/tokenfunplus/Screenly/releases/latest) [View source](https://github.com/tokenfunplus/Screenly)
{: .actions }

Screenly 0.6.0 · Apple silicon · macOS 15 or later · MIT license
{: .requirements }

![Screenly with the step list, video preview, timeline and style inspector](assets/editor.png)
{: .preview }

**Screenly records and edits video. Cove runs the optional AI models on your Mac.** [See how they work together →](#cove)
{: .connection }

New in 0.6.0
{: .edition }

## Let viewers choose the next step
{: #guides }

Switch between video, illustrated guide and interactive demo after recording. Explore the three views below. Select a screenshot to enlarge it.
{: .guide-intro }

[Interactive demo](assets/demo.png) [Illustrated guide](assets/guide.png) [After recording](assets/choose.png)
{: .guide-tabs }

[![Clickable demo with two paths from the first step](assets/demo.png){: loading="lazy" }](assets/demo.png)
{: .guide-art }

- **Choose a frame** Record clicks or add markers. Screenly suggests up to 40 steps. Adjust each screenshot, crop around the control and add a number, arrow or callout.
- **Offer a shortcut** Link a hotspot to a different step. Let new users follow the full setup while returning users skip ahead. Try both paths in Play demo before exporting.
- **Share it offline** Open the exported SVG directly in a browser that permits scripts. Send a PDF or a Markdown folder with images to anyone who prefers written steps.
{: .guide-points }

[Learn how to link hotspots and branches →](https://github.com/tokenfunplus/Screenly/blob/main/Documentation/Guides.md#design-a-clickable-walkthrough)
{: .guide-link }

## From a silent take to a multilingual tutorial
{: #workflow }

- **Start with a silent take** Record a window or open an existing movie. Auto tutorial uses a local Cove model to draft instructions from protected screenshots or the text in them. Add a compatible voice to narrate each step.
- **Update just one step** Find a project by transcript, tag or note. Replace an outdated step with a new take, then check the captions and links. Use Clips to combine or reorder footage in a new project.
- **Prepare each language** Compare English, Chinese and Japanese editions side by side. Check for long silence, black frames and subtitle conflicts. Export a folder per language or queue individual videos in the background.
{: .steps }


## One edit, three platforms
{: #platforms }

Choose **Export for platforms** to save any combination of these MP4s in a new folder. Include a timed SRT file for each version. Your project stays unchanged.
{: .platform-intro }

[![The same Screenly demo exported for YouTube, YouTube Shorts and Xiaohongshu](assets/platforms.png){: loading="lazy" }](assets/platforms.png)
{: .platform-art }

- *16:9* **YouTube** Keep the complete tutorial in landscape, with room to show the whole workspace.
- *9:16* **YouTube Shorts** Pick up to 60 seconds around clicks and markers. Without recorded actions, the clip starts at the beginning.
- *3:4* **Xiaohongshu** Keep the full edit in a taller frame. On wide recordings, both portrait layouts show the overview above a closer view of the action.
{: .destinations }

[See platform export settings →](https://github.com/tokenfunplus/Screenly/blob/main/Documentation/Rendering.md#export-one-or-more-versions)
{: .platform-guide }

## Explore the Mac app
{: #tour }

[Record](#tour){: .mode-0 } [Style](#tour){: .mode-1 } [Captions](#tour){: .mode-2 } [AI Notes](#tour){: .mode-3 }
{: .tour-tabs }

![Screenly recording controls](assets/tour/capture-en.jpg){: loading="lazy" }
{: .tour-image }

### Get ready to record
{: .panel-title }

Choose a display, window or area. Check the preview, available disk space and permissions, then test the microphone and select a camera.
{: .panel-first }

Read a script from the floating teleprompter. Record the cursor separately so you can smooth its motion, highlight clicks or hide it later.
{: .panel-next }

## Try a 36-second edit
{: #try }

Select a line to restore it, then select it again to cut it. Watch how each decision changes the length of this sample recording.
{: .demo-lead }

- [**00:04** *False start* *Let me start that again.*{: .quote }](#try)
- [**00:17** *Repeat* *A curve can change the rhythm.*{: .quote }](#try)
- [**00:27** *Filler* *So, um, yeah.*{: .quote }](#try)
{: .demo-lines }

- **Original** 36.0 s
- **Edited** 29.7 s
- **Removed** 6.3 s
{: .demo-times aria-live="polite" }

In AI Cut, choose Compare this cut. Listen to the same passage with and without the suggested cut in a separate player. All other edits stay in place. In Transcript you can fine-tune the timing of a single word.
{: .demo-hint }

## Check what viewers can see and hear
{: #privacy-review }

- **Follow sensitive details** When you scroll or move a window, automatic masks follow matching text and faces. Hand-drawn masks stay fixed. Choose solid coverage for secrets.
- **Review before export** Privacy review links screen matches, captions, visible shortcuts and brand text to the timeline. Optionally let Cove transcribe the final mix, including replacement narration. Check any skipped items yourself.
{: .review-points }

[How to review and mask a recording →](https://github.com/tokenfunplus/Screenly/blob/main/Documentation/Studio.md#check-and-deliver)
{: .review-guide }

## What you can export
{: #formats }

- **MP4** Queue H.264 or HEVC video with mixed audio and visible captions. Choose up to 60 fps and a maximum long edge of 3,840 pixels.
- **GIF** A silent loop for an issue or a short demo. Trim to 30 seconds or less. Up to 720 pixels on the long edge at 10 fps.
- **SRT** A separate subtitle file with timings adjusted to the edited video. Generate and review captions first.
- **PDF** A single document with step numbers, timestamps, instructions and marked screenshots.
- **Markdown + PNG** A README with relative image links. Move the entire folder together to keep the screenshots in place.
- **SVG** Open the file directly in a browser to follow clickable hotspots, choose a path or play all the steps offline. Static previews may show only the first step.
{: .formats }

## How Screenly works with Cove
{: #cove }

Screenly is a standalone, open-source Mac app. Record, edit and export all three tutorial formats without installing Cove or creating an account.
{: .independent }

Cove is a separate Mac app from the same team, available at hicove.io. It manages local AI models. Through the Cove SDK, Screenly can turn a silent recording into instructions, captions, camera moves and narration. Voice synthesis, image understanding and word timing require compatible models and Desktop apps permissions in Cove.
{: .relation }

[Get Cove at hicove.io ↗](https://www.hicove.io/#download) [Explore the Cove SDK ↗](https://github.com/tokenfunplus/cove-sdk#desktop-apps)
{: .cove-links }

- **Install models** Open Cove on this Mac. Under On this Mac, install a transcription model for captions and a chat model for edits and notes.
- **Create a code** In Cove, open Settings → General → Desktop apps. Name the connection Screenly, enable Audio transcription and any other tools you need, then create a code.
- **Connect Screenly** Enter the code in Connect Cove within five minutes. Keep Cove running. A compatible build can dub English, Chinese and Japanese with installed voices. Word timing requires macOS 26 and an installed speech language.
{: .pair }


## What does Cove receive?
{: .privacy-title }

For AI tasks you request, Screenly sends audio, text or sampled frames to [Cove](https://www.hicove.io/) on this Mac. Auto tutorial uses protected screenshots or text recognized in them. Camera planning can share numbered actions and caption excerpts. Transcription can include trimmed audio. Screen narration reads the original frames before masks are applied.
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
