# Record a swipe and a scroll

Finish or pause the manual guide and quit all copies of FreeTouchTool.
The recorder checks for the app before listening. Keep other apps that use
the same gestures closed. Native macOS gestures can still run.

1. Open `Tools/Record.command` or run `make gesture-record` in the project.
2. Press Return, lift your fingers and wait for **Ready**. Swipe down once
   with three fingers. Lift all fingers and wait for the result.
3. Press Return at the next prompt. After **Ready**, scroll normally with
   two fingers and lift them. Use a clear movement so a stationary touch
   cannot be mistaken for scrolling.
4. Review the results. The swipe should select Minimize once. The scroll
   should produce no gesture and no action. The recorder never sends actions.

The tool waits for half a second of quiet before Ready and after release.
It stops after ten seconds. If a gesture is cut short, the saved file is
marked interrupted. A full buffer stops the run. Repeat a single capture
with `build/gesture-test record --gesture down3` or use `scroll`.

## Review

Each capture has a new folder under `build/Recordings`. These folders are
ignored by Git. Files include relative times, sequence numbers, the opaque
fifth callback value, contact rows in original order (identifier, state,
horizontal and vertical position), fixed settings and expected results.
Check that the rows show the intended movement and a real release. Keep
failed examples for investigation. Do not change expectations to match
observed results. Discard unwanted staged files before sharing.

Run `build/gesture-test replay FILE.json --repeat 100 --trace` with the
printed file path. Check the live and replay results agree. Copy only
reviewed physical files to `Tests/Fixtures` with their original names.
The two names are `down3-typical-001.json` and `scroll-typical-001.json`.
Run `make gestures` to check both, or use
`build/gesture-test replay down3-typical-001 --repeat 100`.

Until the first pair is reviewed, Swift Testing marks the physical test
as skipped. The command `make gestures` requires both files. The synthetic
checks run independently. These two cases only enable the downward swipe.
Replay uses contact timestamps directly and never sleeps. It checks action
selection. Check real window changes separately in the signed release guide.
