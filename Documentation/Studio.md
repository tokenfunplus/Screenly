# Screenly Studio

This guide covers Screenly 0.6.0. The application runs on Apple silicon with macOS 15 or later. Word timing requires macOS 26 and an installed speech language. Make a copy of a project you need to reopen in an older version. Older builds can discard unfamiliar edit settings on save.

## Set up local models

[Screenly](https://github.com/tokenfunplus/Screenly) owns the recording, cuts, preview and export. [Cove](https://www.hicove.io/) manages local models. Pair the two apps on the same Mac through the [Cove SDK](https://github.com/tokenfunplus/cove-sdk). Screenly includes the Swift SDK. Local speech synthesis, visual descriptions and word timing require a compatible Cove desktop build with the corresponding permissions below. Check the available tools in Cove before pairing. Earlier builds can still provide local chat, transcription and image generation when supported.

1. Open Cove and install the models you want in **On this Mac**. Start with a chat model and a transcription model.
2. In **Settings → General → Desktop apps**, choose the permissions for the work below. Enter Screenly as the app name and create a code.
3. In Screenly, open **Connect Cove** and enter the one-time code. Select models for transcription and writing. Refresh after installing models. To change permissions, disconnect and pair again.

| Permission | What it receives | Where to use it |
| --- | --- | --- |
| Audio transcription | Short clips mixed from original audio tracks | Captions or automatic editing |
| On-device word timing | Short audio clips in an installed language | Choose a Word timing entry as the transcription model |
| Local voice synthesis | Individual lines and the selected language | Studio AI → Voice |
| Local image understanding | Original frames for Draft from screen or protected screenshots for tutorial tools | Studio AI → Voice, Auto tutorial, Guide AI or Quality check |
| Image generation | A cover description | AI Notes → Cover brief |

The paired chat model handles text requests such as speech classification, translation and chapter writing. Tools operate independently. A pairing code and grants live only in memory. This build has no cloud or system voice fallback.

Open **Cove** to check the number of available models for each capability. **Install in Cove** means the tool needs a model. **Check pairing permissions** means the current connection lacks access. For dubbing, confirm that an installed voice supports the output language.

## Build a tutorial from screen actions

1. Open a recording and choose **Auto tutorial**. Select an output language. This rebuilds that language edition. Save a checkpoint if you want to compare drafts later.
2. Enable **Scan and mask private text first** to look for private text across the video. This pass skips faces. A local Cove vision model reads protected screenshots. Without vision, Screenly uses local OCR and a Cove writing model to describe actions.
3. Enable **Generate narration and adjust timing** for a matching Cove voice. **Speed up quiet waits** plays detected waits at 4×. Check pauses where a viewer needs time to read.
4. Choose **Build tutorial**. Review the [illustrated steps](Guides.md), switch to **Video** and check the subtitles, camera moves and sound. Use Command-Z to undo the whole draft.

## Make a first cut

Record with the [capture controls](Recording.md) or open a movie with Command-O. Under **Studio AI → Edit**, choose an approach and review the preview. For a silent recording turn off speech cleanup and notes, or draft a narration first.

| Approach | What changes |
| --- | --- |
| Natural | Remove false starts and repeats while leaving filler and pauses |
| Clean | Also remove filler lines |
| Fast | Combine speech cleanup with pause removal |
| Tutorial | Emphasize actions and keep pauses around clicks, markers, focus events and sampled screen changes |
| Product demo | Use cinematic zoom, remove inactive short pauses and play longer inactive waits at 4× |
| Social short | Produce a vertical excerpt up to 15, 30 or 60 seconds with animated captions. Pick a busy interval by click and marker density or ask Cove for an opening line |

To review quiet intervals separately, choose **Studio AI → Edit → Analyze waits**. Preview the suggested ranges before applying 4× playback. Automatic selection can miss a meaningful wait, especially in a long tutorial. Review each cut. Use **AI Cut** to restore rejected takes and the timeline menu to restore manual ranges. The pause detector needs audio. If a model returns an invalid plan, the app keeps your previous edit.

Use **Ask Cove to edit** for requests such as “Find the export demonstration”, “Zoom on the pricing step” or “Trim the first 5 seconds”. Screenly checks line IDs against the visible transcript. At most 80 lines are sampled. Check the proposed action and duration before applying. Clicking a result jumps to it. Explicit short duration commands can be recognized directly. The assistant has no shell, publishing or file-management actions.

## Edit text and timing

- **Transcript** supports search, correcting repeated names, adjusting word boundaries, cutting or restoring a word and splitting or joining lines. Joining is available between adjacent lines without speech decisions or manual cuts. A word cut removes the associated audio and picture. Correcting the spelling alone leaves the sound intact.
- Timing models can return a phrase, word or character. A plain-text transcription has estimated boundaries. Replay the transition after any edit. **Custom filler words** matches phrases of up to eight consecutive tokens.
- The timeline displays source footage, waveform, subtitles, zoom, markers and an optional camera track. Use Command-B to split, select a segment or drag out a range in selection mode. Command-Delete cuts it. The copy control renders an MP4 to the clipboard. Drag caption edges or zoom points to adjust their times.
- Use Command-Z and Shift-Command-Z for undo and redo. Use **Version history** to save a checkpoint and restore a previous edit. Screenly keeps up to 12 versions per project. Search previous movies in **Home**. See [Projects and clips](Projects.md) for retakes and combining movies. Timing and source sampling refer to the original file. Playback and exported subtitles use edited time.

For a suggested speech edit, open **AI Cut → Compare this cut**. Switch between **Before cut** and **After cut** to hear the join with nearby speech. The player keeps manual trims, timing changes and the remaining selected speech cuts. Comparing never changes the project. Close the player and uncheck the line to restore it.

## Terms and pronunciation

Expand **Terms and pronunciation** under **Captions** or **Studio AI → Voice**. Enter a preferred spelling, a comma-separated list of common transcription mistakes and an optional spoken form. For example, enter *Screenly*, *Screly, Scly* and *Screen lee*. Save the term, then choose **Correct existing captions** or start a new transcription. Click a saved term to edit it. The reading is used only when synthesizing new audio. Regenerate existing clips after changing it. Screenly keeps the time span of a corrected phrase when word timing is available. It skips corrections across a manual cut if they would move removed speech back into the captions. A caption with estimated timing and a manual cut must be corrected by hand.

## Voice and translation

1. In **Studio AI → Voice**, choose English, Chinese or Japanese. Choose a matching voice installed in Cove. Examples include Kitten Nano for English, Melo for Chinese and Supertonic for Japanese.
2. For a silent movie, use **Draft from screen**. Screenly samples each retained interval in sections of up to eight seconds, favoring a moment after a click. A vision model sees sampled frames. The OCR option uses Apple Vision locally and sends visible text to the paired chat model. It can miss icon-only interactions. Both workflows read the source before masks.
3. Edit the draft in **Captions**. Join split sentences and correct product names before translation. For a single repair, seek into the caption and choose **Revoice this line**. Otherwise dub all visible lines, translate the subtitles, or do both. Each synthesized line is limited to 480 Unicode scalars. Review translations and pronunciation.
4. A narration clip fits its source interval. Large differences in sentence length can sound rushed. Adjust boundaries or shorten the text and synthesize again. By default the original sound is muted under narration. Adjust the audio mix in **Style**. Editing the text after synthesis requires regenerating the affected clip.

Open **Versions** to add a language with the paired writing model. Screenly translates retained captions and a completed guide together. Enable **Dub translated lines with Cove** before adding the language for timed narration. Each edition keeps its own steps, captions, pace and voice. All share the source, masks and branding.

Choose **Edit** to switch editions. Compare instructions side by side and use **Sync captions** if you want revised steps to replace subtitles. This clears previous narration, so regenerate the voice after editing. **Export all versions…** creates one folder per edition with an MP4, an SRT when subtitles are available and PDF, Markdown and interactive SVG outputs for a completed guide.

## Check and deliver

Choose **Quality check → Start review** to look for black frames, long silence and caption conflicts. With Cove vision, optionally compare instructions with masked screenshots. Click a finding to inspect the moment. The checks sample the recording and can miss issues. Play the exported file and review privacy separately.


**Studio AI → Privacy** samples the retained picture every 125 milliseconds. It runs local OCR and optional face detection when a change is visible or at least once every 750 milliseconds. Related detections form a moving mask in source time. Screenly covers both observed positions as the region moves. Manual masks keep their fixed position. It looks for email addresses, long number sequences, credential patterns, links with query parameters and custom text. Detected text receives a strong Gaussian blur before zoom and scaling. Face masks start with solid coverage. Click a mask timestamp to review the effect or change it between **Blur** and **Solid**. For secrets, choose **Solid**. To cover a missed detail, select a time range and use **Draw a mask**. Visual detection is incomplete. Review intervening frames, scrolling, the camera overlay, voice, captions and exported text separately.

Choose **Privacy review** under **Export** or **Studio AI → Privacy**. Add names or phrases for this editing session, then choose **Start review**. The report links screen matches, subtitles, visible shortcuts and brand text to the edited timeline. **Mask uncovered regions** adds any missing screen masks. Check the result before sharing. A mask changes the picture only.

If a transcription model is connected, leave **Transcribe the final audio mix with Cove** enabled to check speech independently of the captions. Screenly renders the current audio mix locally, including replacement narration, and removes the temporary audio after checking. The report indicates skipped or incomplete checks. Recognition may miss spoken numbers or unusual pronunciations. Review camera overlays, queued snapshots and final outputs separately.

**AI Notes** can generate chapters, channel descriptions, social posts, a blog article, a guide and a cover brief from edited captions. Check drafts for accuracy. Save a generated PNG cover before leaving the panel. Screenly never posts on your behalf.

See [rendering and export](Rendering.md) for style presets, manual zoom, camera effects, playback speed, audio processing, codecs, bitrate and the export queue.

### Run the export queue

1. In the video editor, open **Export**, select MP4, GIF or subtitles, then choose **Add to queue…**. Choose a distinct destination for each file. Screenly saves pending edits and captions locally. Keep linked media available for MP4 and GIF. A queued SRT is self-contained.
2. Open **Settings → Export queue** and choose **Run queue**. The app renders the current list in order in the background. Later additions wait for the next run. Pending entries survive a restart. Run the queue again to restart an interrupted export from the beginning.
3. **Stop queue** keeps unfinished entries. A failure also stops the batch. For a changed destination, use **Change destination…** while stopped, then **Retry queue**. If an input changed, check the project and replace the queued entry.

**Remove and re-add an entry after changing masks, captions or cuts.** Existing entries keep the old edit. Packing a project leaves the queue on this Mac.

## Local files

Projects, checkpoints, generated narration and caches contain unencrypted media or text. The [data guide](Guide.md#local-data) lists their locations. Successful transcription segments can be reused after an interruption. A busy transcription request receives up to two retries. Changes to the source path, size, modification time, model or language invalidate that transcript cache. Clearing cached files does not remove the source recording or project.
