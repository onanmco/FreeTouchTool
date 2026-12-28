> Historical research for the 0.2.0 catalog. See [current checks](testing.md).

# Reports that informed the test suite

Reviewed for macOS 27.3. Reports about other apps suggest ways FreeTouchTool could fail. Only a reproducible observation on our build establishes a FreeTouchTool defect. The [audit](false-positive-investigation.md) covers our own evidence.

| Source | Risk and resulting check | Related cases |
| --- | --- | --- |
| [Apple Support on restricted access](https://support.apple.com/en-us/149699) | Review selected-app permissions. Test a permitted and a denied target only where these states already exist. Never enable an override for testing. | permission-03, permission-04 |
| [Apple Developer Forums on permission requests](https://developer.apple.com/forums/thread/860570) | A request can appear to do nothing. Verify denial feedback and the route to manual selection even when there is no prompt. | permission-09, permission-14 |
| [Apple Developer Forums on event delivery](https://developer.apple.com/forums/thread/866283) | A sandboxed test app reported different results for trusted targets and keyboard events. Check these separately in our locally signed app. | permission-08 |
| [Apple on code identity](https://developer.apple.com/documentation/technotes/tn3127-inside-code-signing-requirements) | Compare executable identity across builds. Capture the access state again after a change. | permission-10, permission-11 |
| [Keyboard Maestro on 27.3](https://forum.keyboardmaestro.com/t/mac-os-27-3-privacy-security-changes/52144) | Check permission instructions for the current system and the exact executable doing the work. | permission-09 |
| [BetterTouchTool on alternating swipes](https://community.folivora.ai/t/trackpad-3-4-finger-swipe-up-down-gestures-are-inconsistent/45902) | Alternate three and four fingers in the same direction. Watch for reuse of the previous action. | accuracy-05 |
| [BetterTouchTool on wake](https://community.folivora.ai/t/trackpad-gestures-not-working-after-waking-up-mac-from-sleep/33977) | A running process may receive no more touches. Check for fresh input after reconnection, and check paused state separately. | lifecycle-05 |
| [BetterTouchTool on repeated keys](https://community.folivora.ai/t/after-first-triggering-shortcut-stops-working/46433) | Repeat shortcuts, including function keys. Verify ordinary typing afterward to detect a modifier left active. | shortcut-09, shortcut-10 |
| [Rectangle issue 1757](https://github.com/rxhanson/Rectangle/issues/1757) | Compare Finder with TextEdit using equivalent disposable windows. Separate application conflicts from missing access. | window-01, window-02, shortcut-02 |
| [AltTab issue 5630](https://github.com/lwouis/alt-tab-macos/issues/5630) | Change focus rapidly. Check the exact target and a second window for unintended actions. | focus-01, focus-05 |
| [MiddleClick on three-finger drag](https://github.com/artginzburg/MiddleClick/blob/main/docs/three-finger-drag.md) | Test drag and tap confusion. Record the existing configuration and leave system gestures unchanged. | accidental-08 |
| [Mac users on intermittent gesture failures](https://www.reddit.com/r/MacOS/comments/qx3utj/) | Compare repeated swipes with other gestures and check whether macOS itself responds. Record uncertainty about the cause. | gesture-18, gesture-19 |
| [Apple's interface testing documentation](https://developer.apple.com/documentation/xcuiautomation/xcuielement) | Keep pointer and keyboard automation distinct from physical contact. Label generated finger data in every result. | gesture-09, window-03 |

Apply [the verification method](testing.md) to these scenarios. Use disposable windows to avoid disturbing existing documents or granting additional access.
