# Recording with Screenly

## Start a take

1. Choose **Display**, **Window** or **Area**, then **Select source**. For a region, drag a rectangle of at least 64 × 64 points. Press Escape to cancel.
2. Confirm the live preview. It refreshes a few times per second while Screenly is active. Check free space, permissions and connected devices under **Recording check**. Grant Screen & System Audio Recording in System Settings and reopen Screenly if macOS asks.
3. Turn on the inputs you want. The microphone and camera are off initially. System audio may include sound outside the visible region. Obtain permission from everyone being recorded.
4. Use the sliders button next to **New recording** to choose resolution, frame rate, countdown and optional controls.
5. Click **Start recording**. You can cancel the three-second countdown. Wait for the red menu bar timer before starting your demonstration.

**To stop**, click the menu bar timer. Right-click or Control-click the timer for additional controls. If the timer is hidden, click Screenly in the Dock to reopen the studio. Shift-Command-Period also stops recording while Screenly is active. Wait until the recording is saved before closing the app. Then choose **Video tutorial**, [**Illustrated guide**](Guides.md) or [**Interactive demo**](Guides.md#design-a-clickable-walkthrough).

## Recording controls

| Control | Behavior |
| --- | --- |
| Pause and resume | Pause closes the screen and input streams and finishes the current take. Resume rechecks the source and starts a fresh take. The time spent paused is excluded. |
| Add marker | Add a flag at the current source time. The flag count appears in the menu bar. |
| Retake segment | End the current take and record its replacement. The previous take stays in the source movie. Screenly applies a reversible cut to the old take after the replacement is recorded. Before the first pause this affects the entire recording so far. |
| Annotate | Choose Pen, Arrow, Rectangle, Spotlight or Temporary blur, then drag on the recording area. Press Escape or right-click to cancel. Each completed mark appears for up to three seconds within that take. |
| Show controls | Reopen the studio to check the timer, marker count and live microphone level. The menu bar also shows a small level meter when the microphone is on. |

Annotations are edit metadata. A temporary blur does **not** redact the original movie. Check the final exported frames before sharing sensitive material.

## Quality and devices

- **Retina** uses the native pixel size within a 3,840-pixel long edge and a 3,840 × 2,160 pixel budget. The other presets limit the long edge to 1,280, 1,920 or 2,560 pixels. Screenly preserves the source aspect ratio and avoids upscaling.
- **30 fps** and **60 fps** set the maximum screen capture rate. The actual rate varies with the source and available hardware.
- **Camera** lets you select an available camera or use the system default. Its movie is saved beside the screen recording with the suffix `.camera.mov`. Keep both files together. Adjust the camera overlay in the editor.
- **Microphone** lets you select an available input. Choose **3s test** to record a short sample, see the input level and hear the result. Screenly removes the temporary test file after playback or cancellation. When system audio is also available, narration and system sounds are separate audio tracks in the recorded movie. Some external players may play only one track.
- **Cursor effects** stores pointer positions, clicks, drags, scroll events and application-switch focus points. Imported videos have no such data.
- **Cursor layer** keeps the original MP4 free of the system cursor. Keep the project with the recording. In the editor, adjust the cursor shape, color, size, smoothing, click animation, idle hiding and magnifier. The magnifier samples the masked picture. Turn off the layer before recording if you want the system cursor embedded in the original movie.

## Floating controls and teleprompter

Use **Floating controls** to move the timer and frequent actions near your demo. Drag the handle to change its position. The close button hides the panel while recording continues. Use the menu bar timer to reopen the controls.

Select **Teleprompter** and enter your script, or use **Draft with Cove** with a topic and a connected local writing model. Review generated instructions before recording. The script stays in memory during this app session and appears above the recording controls. Showing the script also opens the floating panel.

Choose a reading pace or advance cues manually. With the microphone on, **Adapt pace to microphone activity** pauses on silence and estimates your pace from changes in volume. It does not recognize words. Background sounds can advance the script. Without a microphone, cues advance at a fixed pace.

## Optional recording settings

**Hide desktop icons and notification banners** excludes Finder's desktop layers and Notification Center from display and area previews and recordings when macOS exposes them to ScreenCaptureKit. Normal Finder windows are kept. Other apps can draw their own banners and play notification sounds. For silence, enable Do Not Disturb in Control Center yourself. Screenly leaves system Focus settings untouched.

**Follow typing focus** and **Show Command shortcuts in the video** require Accessibility permission under System Settings → Privacy & Security. Both are off initially.

- Typing focus uses the insertion point or text-field bounds when an app provides them through Accessibility. Screenly stores position and time. It skips secure fields and does not retrieve text values.
- Shortcut highlights use a fixed list of common Command combinations and physical ANSI key positions. They do not capture ordinary typing. Shortcut labels remain in project metadata. These labels can still reveal actions taken while another app is active.

**Global shortcuts** are separate from highlights and do not need Accessibility permission. Enable them explicitly and choose four distinct available keys. The defaults below use Control-Shift-Command.

| Shortcut | Action |
| --- | --- |
| Control-Shift-Command-R | Start with the selected source, request source selection if needed, cancel the countdown or stop |
| Control-Shift-Command-P | Pause or resume |
| Control-Shift-Command-M | Add marker |
| Control-Shift-Command-D | Draw with the pen or exit drawing mode |

## Storage and recovery

Original movies are saved under `~/Movies/Screenly`. While recording, Screenly writes takes to a dedicated folder ending in `.takes`. After successful assembly, it removes the joined intermediate files. If capture is interrupted or the disk fills, look there for recoverable screen and input files. They can contain unedited audio or camera footage. Check these files before manually removing anything.

[Return to the user guide](Guide.md)
