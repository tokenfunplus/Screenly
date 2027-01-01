# Publishing a macOS release

Publish from a reviewed commit on `main` with a passing macOS workflow. Keep signing and notarization on an authorized Apple silicon Mac. The public CI workflow only uses ad hoc signing.

## Prepare

1. Update `CFBundleShortVersionString`, increment `CFBundleVersion` in `Info.plist`, and document the changes and compatibility in the changelog.
2. Confirm the release source matches the reviewed commit. Use a clean checkout with the committed `Package.resolved` and unset `SCREENLY_SDK_PATH`.
3. Confirm the pinned SDK revision is reachable from a clean checkout. Verify the speech, vision and timing controls with the matching Cove release.
4. Run `make check`. Verify imports, capture permissions, stopping a recording, audio sources, trimming, AI cuts, captions and exports with non-sensitive sample content. Record any remaining test gaps.

## Sign and notarize

Set `SCREENLY_SIGN_IDENTITY` to the Developer ID Application identity and `SCREENLY_NOTARY_PROFILE` to an existing notarytool Keychain profile. Never put credentials or certificate files in the repository. Run `make release` only when authorized to submit the app and disk image to Apple.

The release script builds the app with the hardened runtime and microphone and camera entitlements, submits a zipped copy, staples and validates the ticket, and checks Gatekeeper acceptance. It creates a disk image containing the app and an Applications shortcut, signs and notarizes the image, and calculates its SHA-256 checksum after stapling.

## Verify and publish

- Run `shasum -a 256 -c SHA256SUMS` in `dist`. Mount the image read-only. Check the bundled app version, architecture, signature, stapled ticket, permission descriptions, icon and licenses. Eject the image.
- Target the exact reviewed commit with the matching `vX.Y.Z` tag. Attach the arm64 DMG and `SHA256SUMS`. Describe the system requirements, optional Cove dependency and known limitations in English.
- Download the public assets again and verify the checksum against the local artifact. Confirm the tag resolves to the intended commit and the website points to the latest release.
