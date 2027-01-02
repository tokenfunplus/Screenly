# Illustrated guides and interactive demos

Use the same steps in a video, screenshot guide and clickable walkthrough. After recording, choose **Illustrated guide** or **Interactive demo**. For an existing movie, open it in Screenly and switch formats above the timeline. The sidebar button shows or hides the steps. Drag the divider to change their width.

## Build a draft

1. Leave cursor effects on while recording. Clicks, markers, splits and visible Command shortcuts can seed a draft. Screenly suggests up to 40 steps. If there are no recorded actions it uses visible captions or samples the edited movie. Writing and exporting a guide work without Cove.
2. Click a thumbnail to inspect a step or seek the video. In the video editor, use **+** to insert a step at the playhead. In a guide, **+** starts a new step about two seconds after the current picture.
3. Edit the guide title and the instructions beneath each picture. Drag **Screenshot** to find a clearer frame. Click the screenshot to position the marker. Choose **Marker** to switch between an arrow, a step number and a callout derived from the beginning of the instruction.
4. Open **Full frame** for a closer view. Screenly centers the crop around the marker and widens it when needed to keep multiple hotspots visible. Return to **Full frame** before placing another point outside the crop.
5. Use the step actions menu or right-click a thumbnail. Move a step, delete it or choose **Merge with next step** to keep the first screenshot and combine the instructions. Check hotspots after merging. These operations leave the video order intact. To change the video sequence, use the [clip editor](Projects.md#assemble-clips).

A video cut hides the corresponding steps and links. Restore the cut to bring them back. **Regenerate steps** replaces the draft, including hidden steps and branch settings. Undo is available. **Replace step** can start a new recording or import a movie for the selected step. Check the result against the old instructions, captions, translated versions and masks. Select **Mark as reviewed** once you have checked a flagged step.

## Update text and narration

**Guide AI** can rewrite the text using a local writing model or describe protected screenshots when a vision model is available. **Translate guide** adds a language version with the title, visible instructions and retained captions translated together. For a guide without captions, Screenly builds subtitles from the translated steps. Use [Versions](Studio.md#voice-and-translation) to reopen an existing language, compare instructions or add a dubbed edition. Review each translation against its picture.

**Sync to video** applies the visible steps in recording order. **Sync captions** replaces the current subtitles and removes prior generated narration. **Sync and narrate** also creates new voice clips with a matching local Cove voice. Check timing, pronunciation and the result of any earlier speech edits. Exporting a guide alone does not replace video subtitles or sound.

## Design a clickable walkthrough

For a three-step setup tutorial, let experienced viewers skip step two.

1. Switch to **Interactive demo**. Select the first step and click the main control in the picture. Its primary hotspot advances to the next step by default. Use the link menu to choose a different destination.
2. Choose **Branch → Link to step 3**, then click the alternate control. The number beside a hotspot identifies its destination. Each step accepts up to six additional links. Place them far enough apart to be easy to select.
3. Choose **Play demo**. Test both paths. **Previous step** returns to the last visited screenshot. **Next step** follows the sidebar order. Left and right arrow keys also work. **Restart** returns to the beginning.
4. **Auto-play** advances in order every five seconds and stops at the last step. Following a hotspot pauses automatic playback. Reorder steps as needed. Explicit links follow their destinations when the order changes.

## Review and export

Every output uses fresh frames with recorded annotations, the current privacy masks and local sensitive-text detection. Guide framing is independent of video cropping, zoom, subtitles and camera overlays. A screenshot can include regions the video hides. **Screenshot privacy** accepts additional names or phrases for this session. Select **Use video branding** to include the movie's logo or brand text. Review those elements separately. Add solid masks to the video where needed and check all pictures and written instructions before sharing.

| View | Export | How to share |
| --- | --- | --- |
| Illustrated guide | PDF | Send the single document. Timestamps follow the edited video. |
| Illustrated guide | Markdown | Keep the README and images directory together so relative links work. |
| Interactive demo | SVG | Choose **Save SVG…** and open the standalone document directly in a browser. It includes the protected images, text, links and player controls and runs offline. |

The SVG uses embedded JavaScript to handle navigation. Image viewers, embedded image tags and hosts with script restrictions may display only the first step. For self-hosting, serve the SVG as a document with the image/svg+xml media type and link to it directly. For readers who cannot run scripts, provide a PDF or Markdown copy. The demo contains no original movie, audio or Cove connection.

[User guide](Guide.md) · [Recording](Recording.md) · [Video export](Rendering.md)
