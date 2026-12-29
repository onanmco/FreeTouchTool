SWIFTC = xcrun swiftc -swift-version 6 -O -target $(shell uname -m)-apple-macosx14.0
CORE = Sources/ContactInput.swift Sources/Trackpad.swift Sources/Tap.swift

build/probe: $(CORE) Tools/Probe.swift
	mkdir -p build
	$(SWIFTC) $^ -o $@

probe: build/probe
	./build/probe 30

APP := build/FreeTouchTool.app
.DEFAULT_GOAL := app
.PHONY: app probe package check verify

build/FreeTouchTool.icns: Tools/Icon.swift
	mkdir -p build/FreeTouchTool.iconset
	xcrun swift $<
	iconutil -c icns build/FreeTouchTool.iconset -o $@

app: $(APP)/Contents/MacOS/FreeTouchTool
	Tools/signing verify $(APP) local.freetouchtool.FreeTouchTool

.DELETE_ON_ERROR:
$(APP)/Contents/MacOS/FreeTouchTool: Makefile Tools/signing $(wildcard Sources/*.swift) Resources/Info.plist build/FreeTouchTool.icns LICENSE
	mkdir -p $(@D) $(APP)/Contents/Resources
	$(SWIFTC) Sources/*.swift -o $@
	cp Resources/Info.plist $(APP)/Contents/
	cp build/FreeTouchTool.icns LICENSE $(APP)/Contents/Resources/
	Tools/signing sign $(APP) local.freetouchtool.FreeTouchTool

.PHONY: setup-signing
setup-signing:
	Tools/signing setup

check: app
	xcrun swift test

package: check
	ditto -c -k --keepParent $(APP) build/FreeTouchTool.zip

verify: package

GESTURE_SOURCES = $(CORE) Sources/GestureSession.swift Sources/Gestures.swift Sources/Preferences.swift \
	GestureTesting/Fixture.swift GestureTesting/Replay.swift GestureTesting/Recorder.swift Tools/GestureTest.swift

.PHONY: gesture-test gesture-record gestures
gesture-test: build/gesture-test

build/gesture-test: $(GESTURE_SOURCES) Makefile
	mkdir -p build
	$(SWIFTC) -D RECORD_CONTACTS $(GESTURE_SOURCES) -o $@

gesture-record: gesture-test
	./build/gesture-test record

gestures: gesture-test
	./build/gesture-test run-all
