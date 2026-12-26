SWIFTC = xcrun swiftc -swift-version 6 -O -target $(shell uname -m)-apple-macosx14.0
CORE = Sources/Trackpad.swift Sources/Tap.swift

build/probe: $(CORE) Tools/Probe.swift
	mkdir -p build
	$(SWIFTC) $^ -o $@

probe: build/probe
	./build/probe 30

replay: $(CORE) Sources/Gestures.swift Tools/Replay.swift
	mkdir -p build
	$(SWIFTC) $^ -o build/replay
	./build/replay

APP = build/FreeTouchTool.app
.DEFAULT_GOAL := app
.PHONY: app probe replay package

build/FreeTouchTool.icns: Tools/Icon.swift
	mkdir -p build/FreeTouchTool.iconset
	xcrun swift $<
	iconutil -c icns build/FreeTouchTool.iconset -o $@

app: $(APP)/Contents/MacOS/FreeTouchTool
	codesign --verify --strict $(APP)

$(APP)/Contents/MacOS/FreeTouchTool: $(wildcard Sources/*.swift) Resources/Info.plist build/FreeTouchTool.icns LICENSE
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	$(SWIFTC) Sources/*.swift -o $@
	cp Resources/Info.plist $(APP)/Contents/
	cp build/FreeTouchTool.icns LICENSE $(APP)/Contents/Resources/
	codesign --force --sign - --timestamp=none $(APP)

package: app
	ditto -c -k --keepParent $(APP) build/FreeTouchTool.zip

.PHONY: session
session: $(CORE) Sources/Gestures.swift Sources/Preferences.swift Sources/Runtime.swift Tools/Session.swift
	mkdir -p build
	$(SWIFTC) $^ -o build/session
	./build/session

CHECK = build/PreviewCheck.app/Contents
.PHONY: preview-check
preview-check:
	mkdir -p $(CHECK)/MacOS
	$(SWIFTC) -D PREVIEW_CHECK Sources/*.swift Tests/settings-swipe/Preview.swift -o $(CHECK)/MacOS/PreviewCheck
	cp Resources/Info.plist $(CHECK)/Info.plist
	plutil -replace CFBundleIdentifier -string local.freetouchtool.PreviewCheck $(CHECK)/Info.plist
	plutil -replace CFBundleExecutable -string PreviewCheck $(CHECK)/Info.plist
	plutil -replace CFBundleName -string PreviewCheck $(CHECK)/Info.plist
	codesign --force --sign - --timestamp=none build/PreviewCheck.app

.PHONY: sanity regression verify
sanity regression verify: app
	python3 Tools/verify.py $@
