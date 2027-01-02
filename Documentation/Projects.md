# Projects, clips and recovery

## Find a project

Click the Screenly logo to return to **Home**. Choose **New recording**, **Open movie** or **Restore archive**. Use **Organize** to mark a favorite, assign a collection or add tags. Search for a title, a phrase in the transcript, a note or a step instruction across language versions.

Screenly saves edits separately from the movie. Keep the source in place. A change to its path, size or modification time can break the association. Use **Version history** for checkpoints of an edit, **Versions** for [language editions](Studio.md#voice-and-translation) and a project archive to move the work to another Mac.

## Assemble clips

1. In **Video**, open **Clips** in the inspector. Command-K also lets you find the panel by name. Wait for audio analysis if pause removal is on.
2. Choose **Reset order → From timeline splits** or **From guide steps**. The latter puts boundaries halfway between successive step screenshots in recording order. To choose a precise boundary, seek in the video and use **Split here**.
3. Open a clip’s menu to move, remove or replace it. Use **Add clips…** to append movies. A movie with a saved Screenly project brings its edits along. **Reset order** rebuilds the list from the current project and discards the proposed changes.
4. Choose **Create new project** to combine the draft. Screenly writes a new sequence in `~/Movies/Screenly` and keeps the original projects intact. The starting project supplies the style and audio settings. Check the joins, particularly where a split crosses a caption or voice clip.

**Record clip** appends a new take. **Record again** replaces the selected clip. Finishing either recording creates the combined project directly. Choose **Back to project** before recording to cancel.

For a single retake, choose **Replace step** in the [step sidebar](Guides.md#build-a-draft). Each step needs a distinct screenshot time. Importing a replacement here also creates the combined project directly. Screenly keeps the previous instruction for review and clears its marker and branch points. Check the new picture, replace missing captions or narration, restore links and review masks in every language before sharing.

## Move or back up a project

With the project open, choose **Settings → Pack project** and select a destination. Copy the complete `.screenly` folder, including `Project.json` and the media files. In **Home**, choose **Restore archive** and select that folder. Screenly creates a new working copy under `~/Movies/Screenly`. Allow space for both copies.

**Treat an archive as private source material.** It includes the full unedited movie, linked camera footage, narration, artwork, the current edit and language versions. Cuts and masks leave the underlying media intact. The archive is unencrypted. Local checkpoint history and the export queue stay on the original Mac. To share a finished tutorial with viewers, [export](Guide.md#edit-and-export) and review the result.

## Recover an interrupted recording

Home checks for unfinished `.takes` folders in `~/Movies/Screenly`. If **Interrupted recording** appears, select a recording and choose **Recover**. Screenly copies the available takes into a new project and keeps the original files. A saved take list preserves order, pointer metadata and retake decisions. Unlisted takes appear separately and may lack that information.

If the camera or microphone file is missing or damaged, try **Recover screen only**. This skips the separate device tracks. A screen movie interrupted before it became playable may be unrecoverable. Check the last seconds, audio sync and retakes before relying on the result. **Show in Finder** opens the originals. **Hide until next launch** dismisses the suggestion temporarily.

[User guide](Guide.md) · [Studio tools](Studio.md) · [Recording](Recording.md)
