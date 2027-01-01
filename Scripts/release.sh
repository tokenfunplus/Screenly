#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

: "${SCREENLY_SIGN_IDENTITY:?Set a Developer ID Application identity}"
: "${SCREENLY_NOTARY_PROFILE:?Set a notarytool Keychain profile}"
if [[ "$SCREENLY_SIGN_IDENTITY" == "-" || -n "${SCREENLY_SDK_PATH:-}" || "$(uname -m)" != arm64 ]]; then
    echo "Release builds require Developer ID, the pinned SDK and native Apple silicon." >&2
    exit 1
fi

version="$(plutil -extract CFBundleShortVersionString raw -o - Info.plist)"
name="Screenly-$version-arm64.dmg"
stage="$(mktemp -d "${TMPDIR:-/tmp}/screenly.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$PWD/dist/Screenly.app"
image="$stage/$name"

notarize() {
    local file="$1" target="$2" status
    echo "Submitting $(basename "$file") to Apple..."
    xcrun notarytool submit "$file" --keychain-profile "$SCREENLY_NOTARY_PROFILE" \
        --wait --output-format json > "$stage/result.json"
    status="$(plutil -extract status raw -o - "$stage/result.json")"
    if [[ "$status" != Accepted ]]; then
        echo "Notarization failed ($status). Check notarytool history and log." >&2
        exit 1
    fi
    xcrun stapler staple "$target"
    xcrun stapler validate "$target"
}

bash Scripts/package.sh
lipo "$app/Contents/MacOS/Screenly" -verify_arch arm64
codesign --verify --strict -R '=anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists' "$app"
ditto -c -k --keepParent "$app" "$stage/Screenly.zip"
notarize "$stage/Screenly.zip" "$app"
spctl --assess --type execute "$app"

mkdir "$stage/image"
ditto "$app" "$stage/image/Screenly.app"
ln -s /Applications "$stage/image/Applications"
hdiutil create -quiet -fs HFS+ -format UDZO -volname Screenly -srcfolder "$stage/image" "$image"
codesign --force --timestamp --sign "$SCREENLY_SIGN_IDENTITY" "$image"
notarize "$image" "$image"
codesign --verify --strict "$image"
spctl --assess --type open --context context:primary-signature "$image"
hdiutil verify -quiet "$image"
mv "$image" dist/
cd dist
shasum -a 256 "$name" > SHA256SUMS
shasum -a 256 -c SHA256SUMS
