# Core checks

Run `make check` after changing code. It builds the release app, verifies its signature and compares the [simulated session](../Tests/replay/prompt.txt) with the expected recognitions. The old sanity, regression and verify commands are aliases for this same quick check.

Use one tester with computer control and a separate reviewer. Keep the exact path, executable digest, before and after observations and verdicts in the ignored build folder. Only four cases remain.

| Case | What to verify |
| --- | --- |
| [Replay](../Tests/replay/) | All supported gestures and enabled match counts. Label this simulated. |
| [Settings](../Tests/settings/) | Save, edit, pause and reopen. Confirm that only development builds show trial controls. |
| [Window](../Tests/window/) | Settings stays safe and only the intended external window minimizes. |
| [Shortcut](../Tests/shortcut/) | Record Command F and observe Find in the target document. |

Quit other copies before launching the candidate. Use a fresh profile, keeping its identifier for the restart check.

```sh
profile=$(uuidgen)
open -n "$PWD/build/FreeTouchTool.app" --env FREETOUCH_PROFILE="$profile" --args --settings
```

Use blank documents and existing permissions. Leave personal settings alone. Restore the previous running copy after testing. Check the target itself and a second untouched window. A request message, the development button and replay cannot prove delivery from a physical gesture. If input or access is unavailable, report the affected step as blocked. Record unexpected results as failures and repeat the affected checks after fixing them. No timed performance runs are required.
