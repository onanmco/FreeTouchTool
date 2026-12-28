# Why the 0.1.1 result was too broad

## Finding

The earlier report said the problem was fixed after checking that Settings stayed open. The team had evidence for a narrow preview behavior. It had no positive test showing that the same production build could still minimize an external window. The report should have separated these results.

## Evidence and corrected verdict

| Check | Evidence | Limit |
| --- | --- | --- |
| Original crash | Two local FreeTouchTool crash reports from 22:44 on December 25, 2026 both showed AppKit minimizing its own window on the background action queue. macOS required the main thread. | Confirmed failure on the prior version. |
| Settings guard at commit `3cef62c` | The [preview exercise](https://github.com/Onanmco/FreeTouchTool/blob/387e742/Tests/settings-swipe/Preview.swift) used Space to generate three swipes. The editor still opened and cancelled. | Simulated only. PreviewCheck had a separate app identity and no Accessibility access. It skipped real input and deliberately suppressed the action while Settings had focus. |
| [Replay and session results](https://github.com/Onanmco/FreeTouchTool/blob/387e742/Tests/RESULTS.md) | Version 0.1.0 counted recognized, enabled mappings as actions. The [session tool](https://github.com/Onanmco/FreeTouchTool/blob/387e742/Tools/Session.swift) supplied its own action function that printed requests. | Simulated only. Neither check verified what happened in another app. |
| Updated copy | The new process launched from Applications. The saved three-finger swipe down still mapped to Minimize window. The permission warning appeared after replacement. | Launch and saved mapping observed. No proof of continued access. |
| User's external action | The running 0.1.1 preview showed three-finger swipe down and “Allow Accessibility to control windows.” | The requested minimize did not run. The permission check stopped dispatch. Successful delivery remains blocked. |

The independent reviewer assessed the narrow [expectations](https://github.com/Onanmco/FreeTouchTool/blob/387e742/Tests/settings-swipe/expectations.txt) correctly. The gap arose when the developer used that verdict to describe a wider result. The reviewer never received evidence of a successful action in a target app.

## What changed with installation

The installed 0.1.1 executable uses a local ad hoc signature. Its designated requirement, the rule macOS uses to identify it, contains a code hash. The saved 0.1.0 executable and installed 0.1.1 executable had different SHA-256 fingerprints (prefixes `b0c69dcdc257` and `79fec2433f34`). The matching app name and bundle identifier alone cannot establish that earlier grants still apply. See [Apple's code signing guide](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements).

A changed identity is a plausible cause, not a proven explanation for the permission state. There was no before-and-after check of the same authorized target. Also, 0.1.1 used a general trust check that could not distinguish which app was authorized. Sending shortcuts uses a different check. A status from a test helper cannot establish the production app's permissions.

## Prevention

Keep the original report as historical evidence. Apply [the testing rules](testing.md) to each build. Pair the negative Settings test with an authorized positive external-window trial. Record target-specific access, shortcut access and independent target evidence before and after any authorized installation. During unattended testing leave the installed app in place. Without permission, record the failed user outcome and block the success criterion. Do not infer that recovery occurred.
