.PHONY: check app run release
check:
	plutil -lint Info.plist Screenly.entitlements Resources/*.lproj/*.strings
	bash -n Scripts/package.sh
	bash -n Scripts/release.sh
	swift test $(if $(SCREENLY_SDK_PATH),,--force-resolved-versions)

app:
	bash Scripts/package.sh

run: app
	open dist/Screenly.app

release:
	bash Scripts/release.sh
