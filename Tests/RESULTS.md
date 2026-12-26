# FreeTouchTool 0.1.0 test report

Tested on macOS 27.3 (26C62), Apple silicon, with Swift 6.4.4.
One agent ran the user tasks. A separate agent reviewed its observations
against each folder's expectations. Accessibility and login settings were
left unchanged.

## Results

| Case | Evidence | Result |
| --- | --- | --- |
| [Trackpad](trackpad/) | Default device started with a 26 by 18 sensor grid and exited cleanly. The example reported one tap. Idle checks of 15 and 480 seconds received zero frames. | Device startup passed. Physical input unverified. |
| [Replay](replay/) | All 17 simulated gestures matched once. Quiet input produced zero actions. A shorter swipe matched only at high sensitivity. Disabling the four-finger tap left the three-finger tap active. | Passed in simulation. |
| [Settings](settings/) | The only initial row was three-finger tap → ⌘ M. The warning and preview were visible. The tester recorded ⇧ ⌘ K, disabled the new row and set sensitivity to 1.2. A new process restored all three changes. Edit, remove and reset worked. | Passed. The original default was restored. |
| [Controls](controls/) | The preview menu offered pause, login and quit. Both pause and resume cycles switched between Paused and Listening without errors. | Passed in Settings. |
| [Background](background/) | Closing the window kept the process running. Three idle samples showed 0.0% processor use and 118464 KiB resident memory. The app bundle sets LSUIElement. | Partial. Computer control could not reach the status icon or inspect the Dock. Reopening from the menu and actual login were untested. |
| [Session](session/) | Simulated inputs showed three contacts and requested ⌘ M once. Disabled and paused taps requested nothing. One double tap requested Zoom only. A later single requested ⌘ M after the delay. Simulated wake restarted the real device unless paused. | Passed with action delivery replaced by logging. |
| [Actions](actions/) | No physical input was available. The app displayed the missing Accessibility notice. | Physical taps, normal use and action delivery across apps unverified. |
| [Recovery](recovery/) | The session tool sent local sleep and wake notifications. The Mac itself did not sleep. | Real wake unverified. |

## Remaining physical check

Use [the probe instructions](../README.md#build-and-check) before relying on
the app. With Settings open, switch to Finder and watch whether dots follow
each finger. Check the three-finger tap label. With Accessibility allowed,
confirm that one tap minimizes exactly one of two disposable windows. Follow
the actions and recovery cases above to finish the hardware checks.
