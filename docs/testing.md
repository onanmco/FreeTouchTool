# Testing FreeTouchTool

## Set up signing once per Mac

Run `make setup-signing`. It creates a 20-year code-signing certificate in the login Keychain and stores its fingerprint in `~/Library/Application Support/FreeTouchTool/signing.sha1`. On the first build, macOS may ask to let codesign use FreeTouchTool Local Signing. Allow works once. Always Allow lets codesign use this key for later builds.

Keep the certificate and its private key. If either is missing, restore the original identity from your backup. A replacement identity may require new permissions. Each app has its own bundle identifier and requires the pinned certificate. Signing does not change system trust or provide Apple notarization.

## Automated checks

Run `make check` after every code change. It builds the production app, verifies its signature and runs Swift Testing. The suite uses saved trackpad input and synthetic cases. It checks gesture recognition, timing and action selection without sending keyboard events or changing windows. It does not verify window changes, native gesture conflicts or permission retention.

Run `make verify` or `make package` to check and zip the signed app. Neither command opens an app or asks for gestures. See the [one-time recording instructions](gesture-recording.md) for collecting missing input.

Past reports remain under `~/Library/Application Support/FreeTouchTool/Manual Tests/`.
