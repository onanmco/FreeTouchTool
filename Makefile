SWIFTC = xcrun swiftc -O -target $(shell uname -m)-apple-macosx14.0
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
