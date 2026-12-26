# How to verify an outcome

## Prepare

- Start with the candidate at `build/FreeTouchTool.app`. Check the full executable path, version, process identifier, signing identity, executable digest, system version and time. Identify the installed copy separately. Record the exact build from the process that ran, not just the project version.
- Run one gesture listener at a time. Use isolated preferences for edits. From the project folder, once other listeners have quit, launch with a fresh profile and reuse its identifier for relaunch checks.

  ```sh
  profile=$(uuidgen)
  FREETOUCH_PROFILE="$profile" build/FreeTouchTool.app/Contents/MacOS/FreeTouchTool --settings &
  ```

  Check that the profile is a valid UUID before launching. An invalid identifier would use the standard preferences. Do not overwrite the installed bundle or the user's preferences. Confirm that the candidate, rather than another copy with the same name, owns the window. If isolation cannot be established, skip unsafe steps and document the block.
- Create blank TextEdit windows and Finder windows in an empty temporary folder. Give test windows distinct safe names or stable window identifiers. Keep a second visible window as a control. Never use an existing user document as a test subject.
- Store run evidence under `build/verification/`. Keep time-stamped attempts separate. For a permanent summary use `docs/test-results/`. Record the case, build identity, preconditions, active target, stimulus, expected result, observed result, evidence references, status, reason, cleanup and independent verdict. Record only test content. Exclude raw touches, unrelated window titles and typed content.

## Exercise the full path

1. **Input.** Use the real editor to save an enabled mapping. Record the chosen gesture and action. Prefer normal visible controls. When no physical input is possible, invoke **Test Action** for the saved action and bring the intended disposable target forward during the countdown. Treat this as an action trial, never as a physical swipe.
2. **Processing.** Check the mapping, target, permission status and reported outcome. Do not use another program to perform the expected action on FreeTouchTool's behalf. During observation avoid clicks, typing or focus changes that could cause or undo the effect. Cancel a risky trial if focus changes unexpectedly.
3. **Independent outcome.** Capture the target's state immediately before the trigger and after the window animation or application response settles. Use computer-control window information, accessibility state or tightly cropped screenshots. Poll within a fixed time limit, initially five seconds after dispatch, and check again one second later. Preserve the sequence for duplicate detection. If the expected change cannot be distinguished from a competing cause, do not pass the case.
4. **Recovery.** Confirm that the candidate process is still alive, the editor opens and cancels, and there is no new crash report. Restore disposable windows and check that unrelated windows and user preferences stayed unchanged. Clean up only the resources created by this run. Restore any temporarily stopped copy to its original running state.

## What counts as independent evidence

| Behavior | Required observation outside the action log |
| --- | --- |
| Minimize | The named window changes to minimized and restores with the same identity. Verify the second window stays visible. Disappearance alone could be a close or crash. |
| Close | Only the intended disposable window closes. The application remains available. A save prompt is a separate outcome. |
| Zoom | Record bounds before and after on a resizable, non-maximized window. Check that a second deliberate zoom restores the starting bounds. |
| Keyboard shortcut | Start with Find hidden in a blank document. A single Command F must open Find in that document. Dismiss it and repeat. Check modifier release with plain typing in a disposable field. |
| Exactly once | Observe one transition for one trigger and no other target change. For repeatable shortcuts use a countable effect. A final state alone cannot prove an exact dispatch count for an idempotent action. |
| Disabled or paused | First confirm a positive control with the same target, action and access. Then check for no change across the whole observation period. A denied permission can otherwise hide a failure. |
| Settings safety | Check that the same window and process survive and remain usable. Pair this with a separate external-window test. |
| Persistence | Quit normally, confirm the process ended and relaunch the same bundle. Read the saved values from the interface. |
| Permissions | Compare the selected target's access and the shortcut capability separately. Compare the app message with the observed result. Missing permission is a block for positive trials. |
| Performance | After startup settles, sample process usage and memory at regular intervals. Require average idle processor use below 1%. Run 30 minutes of repeated activity, compare memory after equivalent idle intervals and investigate sustained growth. A short sample proves neither stability nor long-term memory behavior. |

## Challenge the method

Before relying on a changed observer, challenge it with disposable cases for a claimed success with no change, wrong target, double effect, denied access, crash and disabled action that still runs. Include a genuine successful control. In each case, the judge must distinguish the planted failure from success and identify the failed criterion. Generated evidence can exercise the checking logic but does not establish a real application outcome. Missing or stale records cannot certify the observer.

Use generated frames only for recognition or deterministic boundary coverage when hardware input is unavailable. The [macOS testing interface](https://developer.apple.com/documentation/xcuiautomation/xcuielement) does not establish that a test reached the physical trackpad sensor. Simulated wake notifications test the notification handler only. Record actual touch, wake, login and hardware changes as blocked when unavailable unattended.
