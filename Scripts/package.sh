#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

identity="${SCREENLY_SIGN_IDENTITY:--}"
build=(-c release)
if [[ -z "${SCREENLY_SDK_PATH:-}" ]]; then
    build+=(--force-resolved-versions)
fi
swift build "${build[@]}" --product Screenly
bin="$(swift build -c release --show-bin-path)"

mkdir -p dist
stage="$(mktemp -d "$PWD/dist/.package.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
bundle="$stage/Screenly.app"
resources="$bundle/Contents/Resources"
mkdir -p "$bundle/Contents/MacOS" "$resources" "$stage/AppIcon.iconset"
cp "$bin/Screenly" "$bundle/Contents/MacOS/Screenly"
strip -S -x "$bundle/Contents/MacOS/Screenly"
cp Info.plist "$bundle/Contents/Info.plist"
cp LICENSE ThirdPartyNotices.md "$resources/"
for folder in Resources/*.lproj; do
    plutil -lint "$folder/"*.strings
    destination="$resources/$(basename "$folder")"
    mkdir -p "$destination"
    cp "$folder/"*.strings "$destination/"
done
swift Scripts/Icon.swift "$stage/AppIcon.iconset"
iconutil -c icns -o "$resources/AppIcon.icns" "$stage/AppIcon.iconset"

if [[ "$identity" == "-" ]]; then
    codesign --force --sign - "$bundle"
else
    codesign --force --options runtime --timestamp --entitlements Screenly.entitlements --sign "$identity" "$bundle"
fi
codesign --verify --strict "$bundle"
if [[ -e dist/Screenly.app ]]; then
    mv dist/Screenly.app "$stage/previous.app"
fi
mv "$bundle" dist/Screenly.app
printf 'Built dist/Screenly.app\n'
