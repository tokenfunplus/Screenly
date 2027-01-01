# Screenly user guide

[Installation](../README.md#installation) · [Record](#record) · [Edit and export](#edit-and-export) · [Use Cove](#use-cove) · [Local data](#local-data)

## Language

Use the globe in the toolbar for System, English, Simplified Chinese or Japanese. The choice is saved on this Mac. App controls update immediately. System dialogs use the macOS app language. Generated notes use the selected interface language. Choose the spoken language independently in **Captions**.

## Record

1. Choose **Display**, **Window** or **Area**, then **Select source**. Allow Screen & System Audio Recording in macOS when prompted. Reopen Screenly if macOS asks. For Area, drag a rectangle at least 64 points wide and tall. Press Escape to cancel.
2. Check the preview still. Refresh it after changing the target. Choose **System audio** and **Microphone** independently. The microphone is off by default. Audio can contain sound from outside the visible region. Make sure everyone involved agrees to being recorded.
3. Click **Start recording**. Click the timer in the menu bar to stop. If it is hidden, click Screenly in the Dock and use **Stop recording**, or press Shift-Command-Period with Screenly active.
4. The original H.264 movie stays in `~/Movies/Screenly`. Recording targets 30 fps and fits within a 3840-pixel long edge and a UHD pixel budget. Screenly excludes its own windows when capturing a display.

## Edit and export

- **Open movie** (Command-O) and drag and drop work without screen recording permission. Press Space to play, click the timeline to seek and drag its ends to trim. The timeline displays original time, with darkened cuts. The playback clock displays edited time.
- **Style** adjusts the gradient, inset, rounded frame and shadow. Leave **Cursor effects** on before recording to save pointer movements and clicks for smooth zoom, a soft cursor halo and click rings. You can disable each effect separately in Style. Set zoom to 1× to disable camera movement. Imported movies have no click metadata.
- **Remove pauses** detects low audio energy for at least 1.1 seconds, leaving short handles around speech. It can cut silent visual work. Check playback before exporting. The setting is reversible and requires no model.
- **Export** (Command-E) saves an MP4 with audio and visible captions, a silent looping GIF up to 30 seconds at 10 fps and 720 pixels on the long edge, or an SRT subtitle file. Choose a different name from the source. Changes to the movie do not modify the original.
- **New recording** (Command-N) returns to the recorder. **Resume last edit** reopens the most recent movie. Reopen other originals using Command-O. Screenly identifies the original by path, size and modification time. Moving or changing it starts a new edit.

## Use Cove

Cove is optional. Choose a build with **Settings → General → Desktop apps** on the same Mac. Check for the setting itself. Some builds with the same version number have different desktop capabilities. Install a transcription model and a local chat model under **On this Mac**.

1. In Cove, create a desktop connection with **Audio transcription** enabled. In Screenly, click **Connect Cove** and paste the code within five minutes. Choose the available models. Use **Refresh models** after installing more.
2. In **Captions**, generate and review the text. Screenly mixes audio locally and submits short WAV clips in sequence. The SDK returns plain text. Times are approximate, based on pauses or segments up to six seconds long. Transcription processes the source audio including trimmed sections so edits remain reversible. Overlapping captions may need corrections at cut points.
3. **AI Cut → Auto cut** runs the selected local chat model over the captions in the trimmed range. The app applies cuts immediately to the preview and highlights them on the source timeline. The model classifies complete lines as false starts, repetitions, filler or speech to keep. Screenly maps the classifications to the original cue boundaries, keeping the last of identical adjacent takes and checking matching numeric corrections around a restart. It sends batches of up to 24 cues with two context lines on either side. Invalid or incomplete responses leave the prior edit unchanged.
4. Check the source times and text in **AI Cut**. Uncheck individual lines to restore them, turn off **Apply AI cuts** to compare with the original or choose **Clear AI cuts**. Adjust silence removal independently in **Style**. Cuts affect video, audio, captions, new notes and exports. They never overwrite the original. These are whole-caption edits with approximate boundaries. A false start inside a retained line cannot be cut separately. Review misheard words and cuts before sharing. Regenerating captions clears AI cuts.
5. **AI Notes** uses retained captions and edited timestamps for a title, description and chapters. Screenly anchors chapter times to the edited captions and uses subtitle excerpts if the model omits a heading. For up to four retained cues, each distinct start second gets its own chapter. Long transcripts are sampled to stay inside the model input limit. Review the result, regenerate after changing edits and copy the Markdown.
6. Disconnect from Screenly or revoke the connection in Cove. Pair again after either app restarts or the grant expires. The desktop grant lasts at most 12 hours. Pairing codes and grants stay in memory.

## Local data

Screenly keeps edits, source paths, pointer and click coordinates, caption text, AI cut selections and notes as unencrypted JSON under `~/Library/Application Support/Screenly/Projects`. It remembers the last opened movie in the app preferences. Preview stills stay in memory. No screen content is sent to Cove. Only requested audio clips and transcript prompts go to the local service. Disconnecting, deleting an original or removing the app does not erase project files. Delete unwanted exports and originals separately.
