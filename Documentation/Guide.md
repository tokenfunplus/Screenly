# Screenly user guide

[Installation](../README.md#installation) · [Record](#record) · [Illustrated guides](#illustrated-guides) · [Edit and export](#edit-and-export) · [Use Cove](#use-cove) · [Local data](#local-data)

Explore the [Studio tools](Studio.md), [recording controls](Recording.md) and [rendering options](Rendering.md) in Screenly 0.5.0.

## Language

Use the globe in the toolbar for System, English, Simplified Chinese or Japanese. The choice is saved on this Mac. App controls update immediately. System dialogs use the macOS app language. Generated notes use the selected interface language. Choose the spoken language independently in **Captions**.

## Record

1. Choose **Display**, **Window** or **Area**, then **Select source**. Allow Screen & System Audio Recording in macOS when prompted. Reopen Screenly if macOS asks. For Area, drag a rectangle at least 64 points wide and tall. Press Escape to cancel.
2. Check the preview still. Refresh it after changing the target. Choose **System audio** and **Microphone** independently. The microphone is off by default. Audio can contain sound from outside the visible region. Make sure everyone involved agrees to being recorded.
3. Click **Start recording**. Click the timer in the menu bar to stop. If it is hidden, click Screenly in the Dock and use **Stop recording**, or press Shift-Command-Period with Screenly active.
4. The original H.264 movie stays in `~/Movies/Screenly`. Recording defaults to 30 fps. Studio can also target 60 fps and lets you set the maximum long edge up to 3840 pixels. Screenly excludes its own windows when capturing a display.

## Illustrated guides

When you stop recording, choose what to make. **Video tutorial** opens the timeline described below. **Illustrated guide** creates a draft with a screenshot for each step. The toolbar switches between both views. Imported and reopened movies start in the video editor, where the same guide button is available.

1. Keep **Cursor effects** enabled to capture click targets. For an important moment without a click, add a recording marker or split the timeline. Screenly suggests up to 40 steps using retained clicks, markers, splits and visible Command shortcuts. It uses visible captions when there are no recorded actions, then samples the edited timeline if there are no captions. A marker can use the last visible caption that ended up to two seconds earlier in the same retained segment. A local text scan can identify the button under a click. No model is required.
2. Edit the title, choose a step and write its instruction. Move the screenshot slider to pick a different frame. Click the picture to set a ring and arrow, or choose **Remove marker**. Use the arrows to reorder steps and the plus button to insert one. Changes save with the project. Undo also works after regenerating the draft.
3. **Guide AI** can write instructions from the protected screenshots with a connected Cove vision model. With a writing model alone it can rewrite the existing text. **Translate guide** uses a writing model to replace the title and visible instructions in English, Simplified Chinese or Japanese. Export the first language before translating. Check the result against each picture.
4. **Export** (Command-E) saves a new folder containing a README and relative PNG images, or one PDF with embedded screenshots. Choose the parent folder. Existing exports are preserved. Step timestamps follow edited time, including speed changes.

Cuts hide steps at removed times. Restore the cut to show them again. Other edits do not automatically rewrite existing instructions. **Regenerate steps** replaces the entire draft, including hidden steps. For an updated picture, adjust just that step instead.

Screenshots use the full recorded picture and recorded annotations, without video-only crops, zoom, camera overlays or captions. The preview and exporter reapply the current masks and blur sensitive text found by local OCR. Enter extra private terms for the current session only. Sensitive text in the title or instructions can block export until edited. Review all images, including edges outside the video crop, and add solid masks in the video editor if needed. Automated detection can miss private details. Project files store guide text and source locations, not screenshots.

## Edit and export

- **Open movie** (Command-O) and drag and drop work without screen recording permission. Press Space to play, click the timeline to seek and drag its ends to trim. The timeline displays original time, with darkened cuts. The playback clock displays edited time.
- **Style** adjusts the gradient, inset, rounded frame and shadow. Leave **Cursor effects** on before recording to save pointer movements and clicks for smooth zoom, a soft cursor halo and click rings. You can disable each effect separately in Style. Set zoom to 1× and remove manual and generated keyframes to disable camera movement. Imported movies have no click metadata.
- **Remove pauses** detects low audio energy for at least 1.1 seconds, leaving short handles around speech. It can cut silent visual work. Check playback before exporting. The setting is reversible and requires no model.
- **Export** (Command-E) saves an MP4 with audio and visible captions, a silent looping GIF up to 30 seconds at 10 fps and 720 pixels on the long edge, or an SRT subtitle file. Choose a different name from the source. Changes to the movie do not modify the original.
- **Privacy review** checks the retained footage and caption text. With Cove transcription enabled it can also check the final mix. See [Check and deliver](Studio.md#check-and-deliver).
- **Export for platforms** creates YouTube, Shorts and Xiaohongshu versions with individual subtitles. See [batch export](Rendering.md#export-one-or-more-versions).
- **New recording** (Command-N) returns to the recorder. **Resume last edit** reopens the most recent movie. Reopen other originals using Command-O. Screenly identifies the original by path, size and modification time. Moving or changing it starts a new edit.

## Use Cove

Cove is optional. Choose a build with **Settings → General → Desktop apps** on the same Mac. Check for the setting itself. Some builds with the same version number have different desktop capabilities. Install a transcription model and a local chat model under **On this Mac**.

1. In Cove, create a desktop connection with **Audio transcription** enabled. In Screenly, click **Connect Cove** and paste the code within five minutes. Choose the available models. Use **Refresh models** after installing more.
2. In **Captions**, generate and review the text. Screenly mixes audio locally and submits short WAV clips in sequence. Ordinary transcription returns plain text with approximate timing, based on pauses or segments up to six seconds long. Studio can also use a word timing model when available. Transcription processes the source audio including trimmed sections so edits remain reversible. Overlapping captions may need corrections at cut points.
3. **AI Cut → Auto cut** runs the selected local chat model over the captions in the trimmed range. The app applies cuts immediately to the preview and highlights them on the source timeline. The model classifies complete lines as false starts, repetitions, filler or speech to keep. Screenly maps the classifications to the original cue boundaries, keeping the last of identical adjacent takes and checking matching numeric corrections around a restart. It sends batches of up to 24 cues with two context lines on either side. Invalid or incomplete responses leave the prior edit unchanged.
4. Check the source times and text in **AI Cut**. Use **Compare this cut** to listen to a single change. Uncheck individual lines to restore them, turn off **Apply AI cuts** to compare with the original or choose **Clear AI cuts**. Adjust silence removal independently in **Style**. Cuts affect video, audio, captions, new notes and exports. They never overwrite the original. These are whole-caption edits with approximate boundaries. In Studio use Transcript to adjust individual words. Review misheard words and cuts before sharing. Studio retains matching AI cuts when regenerating captions.
5. **AI Notes** uses retained captions and edited timestamps for a title, description and chapters. Screenly anchors chapter times to the edited captions and uses subtitle excerpts if the model omits a heading. For up to four retained cues, each distinct start second gets its own chapter. Long transcripts are sampled to stay inside the model input limit. Review the result, regenerate after changing edits and copy the Markdown.
6. Disconnect from Screenly or revoke the connection in Cove. Pair again after either app restarts or the grant expires. The desktop grant lasts at most 12 hours. Pairing codes and grants stay in memory.

## Local data

Screenly keeps unencrypted data in the following locations.

- `~/Movies/Screenly` holds original recordings and optional camera movies. Imported videos remain in their original locations.
- `~/Library/Application Support/Screenly/Projects` holds JSON edits, saved versions, media paths, pointer and focus metadata, shortcut labels, captions, glossary entries, mask positions and motion paths, notes and publishing drafts.
- `~/Library/Application Support/Screenly/Narration` holds generated WAV clips referenced by edits and older versions. Restoring the original audio keeps those files for undo.
- `~/Library/Caches/Screenly` holds regenerable waveforms and transcript fragments. The app preferences include the last opened movie, interface language and reusable style settings.

Preview stills stay in memory. Requested operations can send original audio, text or sampled screen frames to the paired local Cove service. Privacy masks do not change source files, cached text, draft content, camera footage or previously queued exports. Removing the app or disconnecting from Cove leaves local data in place. Close Screenly before clearing caches. Removing projects, narration or originals can prevent recovery of saved edits.
