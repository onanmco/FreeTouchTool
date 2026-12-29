# FreeTouchTool

Map a Mac trackpad gesture to a keyboard shortcut or a window action. FreeTouchTool lives in the menu bar, works offline and saves your mappings on your Mac.

**Start here** · [Install](#install) · [Your first gesture](#your-first-gesture) · [Gestures](#gesture-reference) · [Troubleshooting](#troubleshooting) · [Development](#development)

![Settings with two mappings on the left and a three-finger swipe in the live preview on the right](docs/images/settings.png)

*Example settings with sample touches. A fresh profile starts with just three-finger tap → Command M. The second row is the example below.*

## Install

You need a Mac with a compatible trackpad. The build targets macOS 14 or later. Development uses Swift 6 and a recent macOS SDK on Apple silicon. Gesture detection depends on a private Apple framework that can change between macOS releases.

**From a ZIP** — Unzip the package, quit any running copy, drag FreeTouchTool.app to Applications and open it. This project uses a local signature and has no Apple notarization. If macOS blocks a downloaded build, build locally instead of disabling security protections.

**From source** — Install the Apple Command Line Tools with `xcode-select --install` if needed. With a recent Swift 6 toolchain, run the following in Terminal.

```sh
git clone https://github.com/Onanmco/FreeTouchTool.git
cd FreeTouchTool
make setup-signing
make package
open build
```

Run `make setup-signing` once per Mac. It creates a local signing certificate in your login Keychain. If macOS asks to let **codesign** use **FreeTouchTool Local Signing**, **Allow** works once. **Always Allow** lets codesign use that key for future builds.

Quit any running copy. Move **build/FreeTouchTool.app** to Applications and open it there. The ZIP contains the same signed app. The hand icon appears in the menu bar. There is no Dock icon. Choose **Settings…** from the hand menu or open the app again to return to Settings.

## Your first gesture

Try minimizing a blank TextEdit window with a three-finger swipe down.

1. In Settings, touch the trackpad. The blue dots show finger positions. Swipe down and check the gesture name under **Live preview**. While Settings is active, gestures only update the preview.
2. Click **Add Gesture**. Select **Three-finger swipe down** and **Minimize window**. Leave **Enabled** checked and click **Save**.
3. Check [window access](#permissions) for TextEdit. Open a blank document and bring it to the front.
4. Swipe down with three fingers together and lift. The document should minimize. Restore it from the Dock or TextEdit’s Window menu.

<img src="docs/images/editor.png" alt="Add gesture with Three-finger swipe down selected, Minimize window enabled, and an App Exposé conflict warning" width="420">

The warning names a possible macOS conflict. If App Exposé also runs, choose another gesture or review **System Settings → Trackpad**.

### Send a shortcut

Choose **Add Gesture → Four-finger tap → Keyboard shortcut**. Click **Record**, press **⌘ F**, then **Save**. Bring TextEdit forward, close Find if it is open, and tap with four fingers. Find should appear. The shortcut follows the active app, so the same keys can mean different things in different apps.

## Permissions

You can preview touches before granting window control. For a first trial, limit access to the app you plan to control.

- On macOS 27.3, open **System Settings → Privacy & Security → System & App Protection Override**. Use **+ → Choose App…** to select the copy in Applications. Use **Choose Apps** to limit control to TextEdit. Review the options before granting access. [Apple’s permission guide](https://support.apple.com/en-us/149699)
- On earlier systems look for **Accessibility** under **Privacy & Security**. Labels and available choices vary.
- Keyboard shortcuts use a separate permission check. If **⌘ M** is unavailable, try **Minimize window** with access to the target app. Window control alone does not establish that keyboard events are allowed.
- After granting access, quit and reopen FreeTouchTool if the warning remains. Check both permissions after an update. Avoid granting unrestricted access just to diagnose a gesture.

## Gesture reference

| Fingers | Motion | Choices |
| --- | --- | --- |
| 3, 4 or 5 | Tap | Touch and lift together |
| 3 or 4 | Double tap | Tap twice in quick succession |
| 3 or 4 | Swipe | ← Left · → Right · ↑ Up · ↓ Down |
| 2 | Pinch | Move together or apart |
| 2 | Rotate | ↻ Clockwise · ↺ Counterclockwise |

All 17 gestures can run **Minimize window**, **Zoom window**, **Close window** or a recorded shortcut. The front app decides how Zoom behaves and whether closing a document needs confirmation. Try Close only on disposable documents first.

### Manage your mappings

- Double-click a row or choose **… → Edit**. Each gesture has one row. Already assigned gestures disappear from the Add menu.
- Turn off **Enabled** to keep a mapping without running it. Choose **… → Remove…** to delete it.
- Move **Sensitivity** toward High for smaller movements. **Reset** returns it to the default. If single and double taps share a finger count, a single tap can wait up to 310 milliseconds for the second tap.
- Choose **Pause Gestures** in the menu bar or the preview status menu. Choose **Resume Gestures** to reconnect. The editor also suspends recognition while open.
- Choose **Launch at Login** to start automatically. To uninstall, disable that option, quit FreeTouchTool, remove its access in System Settings and move the app to the Trash.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| No window or Dock icon | Open the app again or choose **Settings…** from the menu bar. |
| No dots | Close the editor. Resume if paused. If disconnected, choose **Retry**. Listening means the device started. Touch the trackpad to check actual input. |
| Gesture recognized but nothing happens | Confirm the row is enabled, bring the target app forward and check its permissions. Settings itself is preview-only. |
| Two actions happen | Check macOS Trackpad settings and three-finger drag under Accessibility. Quit other gesture utilities while diagnosing. |
| A shortcut fails in just one app | Try the keys directly in that app. Some commands require a particular window or selection. macOS may reserve a shortcut. |

## Development

FreeTouchTool uses SwiftUI and AppKit. There are no third-party package dependencies. The Makefile builds for the current Mac’s processor. Use a recent SDK that includes the target-specific Accessibility API used in [Actions.swift](Sources/Actions.swift).

```mermaid
flowchart LR
    A[Trackpad contacts] --> B[Recognize motion]
    B --> C{Enabled mapping?}
    C -->|No| D[Preview only]
    C -->|Yes| E{Settings active?}
    E -->|Yes| D
    E -->|No| F[Check front app and access]
    F --> G[Window control]
    F --> H[Keyboard shortcut]
```

| Command | Purpose |
| --- | --- |
| `make setup-signing` | Create or reuse the local signing certificate once per Mac |
| `make check` | Build, verify the signature and run Swift Testing |
| `make package` | Check and create `build/FreeTouchTool.zip` |
| `make manual` | Open or resume the separate manual guide with the checked release |
| `make report` | Read the latest saved results |
| `make verify` | Run the automated checks and prepare the guided tests |
| `make probe` | Inspect trackpad contact counts for 30 seconds |
| `make gesture-test` | Build the gesture recorder and replay tool |
| `make gesture-record` | [Record a swipe and a scroll](docs/gesture-recording.md) |
| `make gestures` | Replay both reviewed recordings 100 times |

Keep the original signing key. The build stops if that key or its certificate is missing.

### Verify a release

1. Quit FreeTouchTool and run `make verify`. This runs the automated checks and opens the manual guide.
2. Confirm that Settings shows **Test profile**. Complete the 10 steps with a trackpad and blank TextEdit documents. The guide saves each answer. To continue later, click **Pause** and run `make manual` when ready.
3. Run `make report` to check the results. All 10 steps must pass on the same build. Reopen FreeTouchTool normally to use your personal mappings.

See the [testing guide](docs/testing.md) for update checks and saved reports.

### Source map

| Area | Files |
| --- | --- |
| Device input and recognition | [Trackpad](Sources/Trackpad.swift), [Tap](Sources/Tap.swift), [Gestures](Sources/Gestures.swift) |
| Mapping storage, focus and dispatch | [Preferences](Sources/Preferences.swift), [Runtime](Sources/Runtime.swift), [Actions](Sources/Actions.swift) |
| Menu bar, settings and recording | [App](Sources/App.swift), [Settings](Sources/Settings.swift), [Editor](Sources/Editor.swift) |

The device layout follows the [MultitouchSupport header](https://github.com/lauschue/Remotastic/blob/main/MultitouchSupport.h). See [Swift tests](Tests/) and the [manual guide](Manual/).

## License

[MIT](LICENSE)
