SWIFTC = xcrun swiftc -swift-version 6 -O -target $(shell uname -m)-apple-macosx14.0
CORE = Sources/ContactInput.swift Sources/Trackpad.swift Sources/Tap.swift

build/probe: $(CORE) Tools/Probe.swift
	mkdir -p build
	$(SWIFTC) $^ -o $@

probe: build/probe
	./build/probe 30

APP := build/FreeTouchTool.app
.DEFAULT_GOAL := app
.PHONY: app probe package check manual verify report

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

GUIDE = build/ManualTests.app
GUIDE_BIN = $(GUIDE)/Contents/MacOS/ManualTests
$(GUIDE_BIN): $(wildcard Manual/*.swift) Manual/Info.plist Tools/signing
	mkdir -p $(@D)
	$(SWIFTC) -parse-as-library Manual/*.swift -o $@
	cp Manual/Info.plist $(GUIDE)/Contents/
	Tools/signing sign $(GUIDE) local.freetouchtool.ManualTests

manual: package $(GUIDE_BIN)
	Tools/signing verify $(GUIDE) local.freetouchtool.ManualTests
	open "$(CURDIR)/$(GUIDE)"

verify: manual
	@echo "Automated checks passed. Check make report for manual results."

report:
	@Tools/report

GESTURE_SOURCES = $(CORE) Sources/Gestures.swift Sources/Preferences.swift \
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
