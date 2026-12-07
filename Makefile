APP := build/Quick Note.app

.PHONY: app run test

app:
	swift build -c release
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	install -m 755 "$$(swift build -c release --show-bin-path)/QuickNote" "$(APP)/Contents/MacOS/QuickNote"
	cp packaging/Info.plist "$(APP)/Contents/Info.plist"
	cp packaging/AppIcon.icns "$(APP)/Contents/Resources/AppIcon.icns"
	codesign --force --sign - "$(APP)"

run: app
	open "$(APP)"

test:
	swift test
