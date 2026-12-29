# Testing FreeTouchTool

## Set up signing once per Mac

Run `make setup-signing`. It creates a 20-year code-signing certificate in the login Keychain and stores its fingerprint in `~/Library/Application Support/FreeTouchTool/signing.sha1`. On the first build, macOS may ask to let codesign use FreeTouchTool Local Signing. Allow works once. Always Allow lets codesign use this key for later builds.

Keep the certificate and its private key. If either is missing, restore the original identity from your backup. A replacement identity may require new permissions. Each app has its own bundle identifier and requires the pinned certificate. Signing does not change system trust or provide Apple notarization.

## Automated checks

Run `make check` after every code change. It builds the production app, verifies its signature and runs Swift Testing. The suite uses synthetic trackpad frames, controlled timestamps, temporary preferences and simulated focus and access. Keyboard events are inspected without sending them. No physical input is needed.

Run `make package` to check and zip the app. The guide stays outside the ZIP. To check permission retention, note both permissions on the previous signed build, quit it, back it up and replace it in Applications with the changed release from the ZIP. Compare the readings before granting anything again. If access was just granted, quit and reopen the app.

## Guided checks

1. Quit other copies of FreeTouchTool and the guide. Run `make verify` to run checks, package and open the guide. Use `make manual` to open or resume it with a checked package.
2. The guide checks the certificate and compares the SHA-256 executable fingerprint of the extracted app with the tested build. It uses the installed release when it matches. Otherwise it runs the extracted copy under `build/Manual`. Check the path in the report before testing an update.
3. Confirm the **Test profile** label in Settings before making changes. Each run uses a separate set of mappings. Use **Open test app** after quitting the test copy. Opening the app directly uses personal settings.
4. Use blank TextEdit documents. Read the instructions, focus the target and perform the gesture before returning to the guide. Check the actual window or Find bar. Record missing permissions or unavailable physical input as **Blocked** and unexpected behavior as **Fail**.
5. Notes save as you type. Pause or close the guide to quit the test copy. Run `make manual` again to continue. A different build or path starts a separate run. After finishing, reopen the installed app normally.

## Results

Run `make report` to read the latest summary. It returns a failure code for missing, incomplete, blocked or failed results, and for a different current executable. Opening the guide does not mean the checks passed. Only a full set of passes for the current release counts.

Each run keeps `report.json` and `report.md` under `~/Library/Application Support/FreeTouchTool/Manual Tests/<run identifier>/`. You can read these files without the guide. Cleaning the build folder keeps these reports. Keep earlier reports when fixing issues.

When working with an assistant, have it run `make verify` and stop after opening the guide. Complete the steps independently. When you return, the assistant reads `make report`, fixes failures, runs the automated checks and prepares a new run.

## Gesture recordings

Follow the [recording guide](gesture-recording.md) to capture and review
a three-finger swipe down and a two-finger scroll. Run `make gestures` to
require both recordings. Check actual window behavior in the manual guide.
