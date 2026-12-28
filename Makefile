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
	./build/replay > build/replay.log
	diff -u Tests/replay/expectations.txt build/replay.log
	@echo "Gesture replay matched. Real actions still need observation."

APP := build/FreeTouchTool.app
DEV := build/FreeTouchToolDev.app
.DEFAULT_GOAL := app
.PHONY: app probe replay package

build/FreeTouchTool.icns: Tools/Icon.swift
	mkdir -p build/FreeTouchTool.iconset
	xcrun swift $<
	iconutil -c icns build/FreeTouchTool.iconset -o $@

app: $(APP)/Contents/MacOS/FreeTouchTool
	Tools/signing verify $(APP) local.freetouchtool.FreeTouchTool

dev: $(DEV)/Contents/MacOS/FreeTouchTool
	codesign --verify --strict $(DEV)

$(DEV)/Contents/MacOS/FreeTouchTool: FLAGS := -D DEVELOPMENT
$(DEV)/Contents/MacOS/FreeTouchTool: BUNDLE := $(DEV)
$(APP)/Contents/MacOS/FreeTouchTool: BUNDLE := $(APP)
$(APP)/Contents/MacOS/FreeTouchTool $(DEV)/Contents/MacOS/FreeTouchTool: Makefile $(wildcard Sources/*.swift) Resources/Info.plist build/FreeTouchTool.icns LICENSE
	mkdir -p $(@D) $(BUNDLE)/Contents/Resources
	$(SWIFTC) $(FLAGS) Sources/*.swift -o $@
	cp Resources/Info.plist $(BUNDLE)/Contents/
	@if [ "$(BUNDLE)" = "$(DEV)" ]; then plutil -replace CFBundleIdentifier -string local.freetouchtool.FreeTouchTool.dev $(BUNDLE)/Contents/Info.plist; fi
	cp build/FreeTouchTool.icns LICENSE $(BUNDLE)/Contents/Resources/
	Tools/signing sign $(BUNDLE) $$(plutil -extract CFBundleIdentifier raw $(BUNDLE)/Contents/Info.plist)

package: app
	ditto -c -k --keepParent $(APP) build/FreeTouchTool.zip

.PHONY: dev check sanity regression verify
check: app replay
	@echo "See docs/testing.md for the short user checks."

sanity regression verify: check

.PHONY: setup-signing
setup-signing:
	Tools/signing setup
