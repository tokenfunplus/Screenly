# Style, timing and export

Open **Style** to adjust the movie. Screenly uses the same cuts, speed ranges, overlays and audio mix for playback and export. Preview uses a maximum long edge of 1920 pixels at 30 fps, or 60 fps for a 60 fps Screenly recording. Review the exported file at full size before sharing it.

## Compose a frame

- **Canvas** keeps the original shape or fits the recording inside 16:9, 9:16, 1:1, 4:3 or 3:4. The picture keeps its proportions. For a portrait video made from a wide screen, add zoom keyframes to make small controls easier to read.
- **Frame and branding** adjusts the corners, border and shadow. Choose a local image for the background or logo, or enter a text watermark. Check for overlap with the camera and captions.
- **Subtitle appearance** controls the typeface, size, outline, background opacity and fade. Enable **Show on video** in **Captions** to include them in the picture.
- **Style templates** saves the current visual settings under a unique name on this Mac. Click a name to apply it to another edit. Templates refer to external image files by path. Keep those files available. Each project retains its own keyframes, cuts, speeds and audio settings.

## Direct the camera

In **Studio AI → Edit**, choose **Plan camera moves**. Screenly finds clicks, focus changes and regions of visual activity on retained footage. With a connected local chat model, enable **Let Cove choose actions and timing from captions** to send numbered actions and nearby caption excerpts to Cove. The model chooses from those actions and recommends zoom and hold times. If it returns an unusable plan, Screenly uses local motion analysis and shows a notice.

Inspect the new keyframes in the timeline. Dragging one turns it into a manual keyframe. Replanning or choosing **Remove generated moves** leaves manual points in place.

With **Cursor effects** enabled during [recording](Recording.md), **Auto zoom** can follow recorded clicks and focus events. **Natural** blends nearby actions. **Cinematic** uses longer transitions. **Tutorial** also looks for deliberate pointer stops and holds each focus longer. Use **Camera movement** to adjust easing, transition speed and pointer highlights. The halo is an overlay. With **Cursor layer** enabled at capture time, choose an arrow, dot or hidden cursor, set its color and size, and adjust smoothing, click feedback, idle hiding and magnification. The magnifier enlarges the masked frame. A system cursor recorded directly in the movie remains visible even when the halo is off.

Manual keyframes work on imported movies too.

1. Seek to the moment to emphasize. In **Camera movement**, drag the target on the frame map or use the X and Y sliders.
2. Choose **Keyframe zoom** from 100% to 400% and click **Set keyframe**. Setting another keyframe at the same time replaces it.
3. Set a second keyframe less than four seconds later in edited time for a continuous pan or zoom. An isolated keyframe eases back to the automatic framing. A keyframe inside a cut has no effect.
4. Click a keyframe timestamp to revisit it. To keep the picture still, set **Auto zoom** to 1× and remove manual keyframes.

**Camera overlay** appears for recordings with a separate camera movie. Set its corner, shape and size, or hide it. **Blur background** and **Cutout** use local person segmentation and can miss edges or moving objects. Hide the camera if the background must remain private. Keep the original screen movie together with its `.camera.mov` file.

## Check sensitive content

Under **Privacy masks** in Style or **Studio AI → Privacy**, click **Draw a mask** to select a rectangle on the original frame. Drag in either direction or enter the left, top, width and height as percentages. Apply it to the selected range or full trim. Use the timestamp to review it in the player.

Screenly applies strong Gaussian blur to detected text. Face and hand-drawn masks default to solid coverage. Change individual effects in the list. Solid coverage takes precedence where masks overlap. Both effects apply before camera zoom and export scaling. Use solid coverage to hide secrets. Automatic detections follow matched regions as they move. A path icon marks a tracked mask. A manually drawn rectangle stays fixed. Review the first and last frames of each mask as well as any scrolling, resizing and transitions. Decorative blur and camera effects can leave details visible. Check camera footage, spoken audio, shortcut badges, captions, watermarks and subtitle files separately. The original files still contain the unedited content.

## Set timing and sound

In **Playback speed**, select a rate from 0.25× to 8× and apply it to a timeline selection or the full trim. Apply 1× to clear a change over just that interval. Choose **Reset all speeds** to remove every speed change. Cuts still remove footage inside a speed range. The list uses source timestamps and the player uses edited time. Captions, narration, camera footage and exported subtitle times follow the edit.

Under **Audio mix**, adjust **Original track** and **Second track** in movie track order. The second slider has no effect on a single-track movie. Additional narration clips must occupy separate source intervals. Each clip stretches to fit its interval. The original sound is muted under narration by default. Raise **Original under narration** to retain some ambience.

Speech processing runs locally on the original audio tracks. **Reduce background noise** attenuates quiet sounds, **Reduce room reflections** softens low-level tails, and **Balance speech levels** evens out voice volume. Strong echoes and competing voices can remain. Listen for clipped word endings and disable processing if it affects quiet speech or system audio.

## Export one or more versions

To prepare several destinations together, set the MP4 options and click **Export for platforms**. Select any combination of YouTube (16:9), YouTube Shorts (9:16) and Xiaohongshu (3:4). Select **Include SRT per platform** for a separate timed subtitle file beside each movie. Choose a parent folder. Each batch creates a new subfolder and leaves the original edit unchanged.

Shorts selects up to 60 seconds near a concentration of clicks and markers, preferring nearby caption boundaries. With no recorded actions it starts at the beginning. The other two versions retain the full edit. For wide sources the tall layouts keep a full overview above an enlarged view of the current focus. Both use the masked picture. Inspect the final results before uploading. Screenly does not publish them.

Press Command-E and select a format.

| Format | Settings and limits |
| --- | --- |
| MP4 | H.264 or HEVC, subject to encoder support on this Mac. Choose a maximum long edge of 1280, 1920, 2560 or 3840 pixels. Smaller sources keep their long edge. Choose 24, 25, 30, 50 or 60 fps and automatic encoding or a target video bitrate from 2 to 80 Mbps. Includes the audio mix and visible captions. |
| GIF | Silent loop up to 30 seconds of edited time, 10 fps, maximum long edge of 720 pixels. |
| SRT | UTF-8 subtitles with adjusted timestamps. Text is available even when captions are hidden on the picture. Visual styling stays in the video. |

Use **Save As…** for one file. For multiple versions, choose **Add to queue…** and a distinct destination for each version. Each entry remembers the current edit and export settings. Close the panel to change the edit, then reopen it to add another version. Keep all input files available until the queue finishes.

### Run the export queue

1. Choose **Run queue**. Screenly processes the current entries one at a time in the background. You can close the panel and keep editing. Entries added during a run wait for the next run.
2. Open **Export queue** from the toolbar to see the active file, progress and estimated time left. The estimate appears after rendering starts and can change with scene complexity.
3. Choose **Stop queue** to cancel the active render and retain the pending jobs. Screenly removes successful jobs. After a stop or an error, the unfinished file starts over on the next run.
4. If the destination changed while waiting, use the folder button to choose a new destination and retry. If input media changed, check the project, remove the failed entry and queue a fresh version.

The pending queue persists locally in `~/Library/Application Support/Screenly/Queue/Exports.json`. It includes file paths, captions and editing decisions. It does not duplicate the media. When Screenly reopens, check the pending versions and choose **Run queue** to continue. **Changes to privacy masks or captions do not update queued versions.** Remove outdated versions and add them again.

### Share an export

Check the exported file for private content. Drag its name from the completion banner into another app, copy the file to the clipboard, choose **Share…** to open the macOS sharing picker, or select **Show in Finder**. For a multi-file export the banner shows the latest completed item. Project archives contain unedited source media, so the banner only offers **Show in Finder** and **Close** for those archives.
