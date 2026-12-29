# Record trackpad gestures once

Quit FreeTouchTool. Open `Tools/Record.command` or run `make gesture-record`.
Press Return for each prompt. Keep fingers off the trackpad until Ready,
perform the named gesture once and lift all fingers. For a double tap,
tap twice quickly. Native macOS gestures may still run. The recorder
does not send actions or change settings.

The recorder checks live decisions against 100 replays. Successful recordings
go into `Tests/Fixtures`. Type q at a prompt to stop. Reopen the recorder to
resume with the first missing gesture. Retry failed attempts at the prompt.
Raw attempts remain under the ignored `build/Recordings` directory.

Each file contains relative timing, sequence numbers, an opaque callback
value, finger identifiers, states, coordinates, fixed test settings and
expected results. Keep one physical sample per gesture and one ordinary
two-finger scroll. Commit the successful files with the tests.

Use `make gestures` to check the full set. To inspect one recording, run
`build/gesture-test replay down3-typical-001 --repeat 100 --trace`.
Use `build/gesture-test record --gesture down3` for a separate staged
attempt without replacing an existing recording.
