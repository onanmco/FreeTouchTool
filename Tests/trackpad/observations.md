# Trackpad check

On macOS 27.3 (26C62, arm64), the default MultitouchSupport device
started and reported a 26 by 18 sensor grid. A 15 second idle run
returned zero frames. A simulated three-finger tap produced one
recognition. Computer control cannot touch the physical sensor.
Actual positions, path identifiers, timing and tap counts need a
physical test. An idle run cannot establish whether delivery works.
No raw touch samples were saved.

A second idle run of 480 seconds also ended with zero frames. No physical
interaction took place during either run.
