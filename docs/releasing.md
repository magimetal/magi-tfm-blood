# Releasing

## Set up signing once

Install a **Developer ID Application** certificate and its private key on the release Mac. This requires Apple Developer Program membership. Run the following command to save a notarization profile in your Keychain. Enter credentials at the prompts, not in the repository or command line.

```sh
xcrun notarytool store-credentials tfm-notary
```

## Build the release ZIP

Start with a clean checkout of the release tag. For a new release, update `CFBundleShortVersionString` and increment `CFBundleVersion` in `native/Info.plist`. Update the changelog and tag the resulting commit with the matching version. Keep the bundle identifier unchanged.

Run this command using the exact name of the signing identity on your Mac:

```sh
DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=tfm-notary ./release-app.sh
```

The script signs the app with the hardened runtime, submits it to Apple's notary service, and staples the ticket. It checks the app extracted from the final ZIP before placing the archive in `dist/`. For v0.1.0 the archive is `dist/ThreeFingerMiddleBlood-0.1.0-macos-arm64.zip`.

If Apple reports a failed submission, use the submission ID printed by the script to read the log:

```sh
xcrun notarytool log SUBMISSION_ID --keychain-profile tfm-notary
```

## Verify the download

Attach the ZIP to the GitHub release. On a second Apple Silicon Mac, download and unzip it, then open the app from Applications. Confirm that Gatekeeper accepts it, that the app stays out of the Dock, and that a three-finger tap works after you grant Accessibility permission. For an upgrade, also check that the toggle and permission carry over.

## Regenerate the Finder icon

The app bundle uses the checked-in `native/AppIcon.icns`. To rebuild it from the drawing source:

```sh
swift tools/draw-icon.swift dist/AppIcon.iconset
iconutil -c icns -o native/AppIcon.icns dist/AppIcon.iconset
```
