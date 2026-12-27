# FreeTouchTool

FreeTouchTool is an offline menu bar app for macOS. It reads the default
trackpad and runs shortcuts or window actions in the front app. The only
starting mapping is **three-finger tap → ⌘ M** (Command M).

## Install

1. Quit any running copy. Copy `build/FreeTouchTool.app` to Applications.
   If you have the zip file, open it first.
2. Open FreeTouchTool. Its hand icon lives in the menu bar. Choose
   **Settings…** there to show the window again.
3. Try the preview before granting access. Move one finger, then tap lightly
   with three fingers together and lift them. The dots should follow your
   fingers and the preview should name the tap.
4. On macOS 27.3, open **System Settings → Privacy & Security → System &
   App Protection Override**. Use **+ → Choose App…** to select the exact
   copy of FreeTouchTool you run. Select **Choose Apps** and choose just
   the app you want to control, such as TextEdit. Review **Ask First**
   before allowing ongoing access. Avoid bypassing system protections.
   Earlier versions may call this setting Accessibility or Device Control
   and Data Access. See [Apple’s permission guide](https://support.apple.com/en-us/149699).
5. For a limited-access trial, assign **Minimize window** to an enabled
   gesture. Bring a blank TextEdit window to the front and try the gesture.
   Check that exactly that window minimizes. Permission to control a window
   may still leave keyboard shortcuts such as Command M unavailable.

The build is locally signed for personal use. It has no Apple notarization.
If macOS blocks a downloaded copy, build from source locally. Keep macOS
security protections enabled. The app uses a private Apple framework and
does not support Mac App Store distribution.

## Configure

- **Add Gesture** lists gestures with no existing mapping. Choose a window
  action or **Keyboard shortcut → Record**, then press the key combination.
  Click Save. The recorder only listens while active in this app. Shortcuts
  reserved by macOS may never reach the recorder.
- To check delivery without making a gesture, open the editor and select
  a running app under **Test in**. Make sure its front window is disposable.
  Click **Test Action** and check the app name during the 12-second countdown.
  With **Switch manually**, switch to the target after the countdown starts.
  Leave it in front. Use **Stop Test** to cancel. The action is real, so
  never try Close on work you need. Check the target window directly.
  A request message alone does not confirm that anything changed.
  A shortcut trial also needs window access to check the target safely.
- Double-click a row or use its **…** menu to edit. The switch disables a
  mapping. **… → Remove…** asks before deleting it.
- Tap with three, four or five fingers. Double tap with three or four.
  Swipe with three or four fingers in any main direction. Pinch or rotate
  with two fingers. Raising sensitivity makes smaller movements count.
- A single tap waits up to 310 milliseconds when its double tap has an
  enabled mapping. Otherwise the first tap fires immediately. Repeated
  contacts in the same movement do not repeat the action.
- While Settings is active, gestures only update the preview. Switch to
  another app to run actions, even with Settings still visible.
  Opening the editor temporarily stops recognition.
- Use **Pause Gestures** to stop reading the device and **Resume Gestures**
  to reconnect. The menu bar and preview status menu also offer **Launch
  at Login** and **Quit FreeTouchTool**. Set up login after installing.
- Settings stay in local user preferences. No touch history is written to
  disk. There is no network connection, account or cloud service.

## Troubleshooting

- **Two actions at once** — Look under **System Settings → Trackpad** for
  matching gestures, especially Look up, Mission Control, App Exposé, zoom
  and rotation. Also check three-finger drag under Accessibility. Change the
  mapping or turn off the conflicting gesture yourself. FreeTouchTool never
  edits those settings.
- **No dots** — Confirm the status says Listening. Pause and resume, or
  choose Retry after a connection error. Listening means the device started.
  Only actual contact confirms that the system is delivering data. Try the
  probe below. macOS updates can change the private interface.
- **Dots but no action** — Check the switch and the permission notice.
  Check that the current copy has access to the app in front after an update.
  Try Finder. Some apps ignore shortcuts or have no accessible window
  buttons. A sent shortcut does not guarantee the app acted on it.
- **Missing icon** — Check for hidden menu bar items. With FreeTouchTool
  quit, `open /Applications/FreeTouchTool.app --args --settings`
  opens Settings on that launch.
- **Remove** — Turn off Launch at Login, quit, remove its access in
  Privacy & Security and move it to the Trash.

## Build and check

Use Apple's Command Line Tools with Swift 6 and a recent macOS development
kit. Run from the project folder. The build targets macOS 14 or newer for
the current processor. Testing here used macOS 27.3 on Apple silicon.

| Command | Result |
| --- | --- |
| `make package` | Builds and verifies the app and creates `build/FreeTouchTool.zip` |
| `make sanity` | Starts the short set of essential checks |
| `make regression` | Runs the broader checks for changes and previous bugs |
| `make verify` | Checks verification coverage. Follow the [mandatory testing rules](docs/testing.md) for independent review |
| `make probe` | Listens for 30 seconds and prints counts without storing positions |
| `make replay` | Simulates all 17 gestures and ordinary movement |
| `make session` | Exercises the device and simulated wake events with actions replaced by log messages |

For the probe, switch to Finder, move a finger and tap once with three
fingers. Check for moving frames, three peak contacts and one tap. See
[the original report](Tests/RESULTS.md) and [its audit](docs/false-positive-investigation.md) for the limits of the old checks.

The private device interface is isolated in `Sources/Trackpad.swift`.
Its layout follows the [MultitouchSupport header](https://github.com/lauschue/Remotastic/blob/main/MultitouchSupport.h).
The app has no third-party dependencies.

## License

[MIT](LICENSE)
