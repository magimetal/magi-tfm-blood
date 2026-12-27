# Releasing

## Azure Pipelines

Use `azure-pipelines.yml` for a manual release from a reviewed `main` commit. The pipeline checks the app sources against the tag for the version in `native/Info.plist`. The original v0.1.0 tag predates this pipeline. Don't move it to include release tooling.

1. Reserve the `k8s-mac` pool for trusted jobs. Its Apple Silicon agent needs macOS 15+ and the Xcode Command Line Tools. The job uses Blood 0.0.22 from PATH if available. Otherwise, it downloads the official archive to the agent’s temporary directory and verifies its pinned SHA-256 before extraction.
2. In **Pipelines → Library**, confirm that the two filenames in `Teragon-Apple-Distribution` match Secure Files: `APPLE_CERTIFICATE_FILE` (Developer ID Application .p12 with private key) and `APPLE_API_KEY_FILE` (App Store Connect team .p8). Keep `APPLE_CERTIFICATE_PASSWORD` secret. Set `APPLE_SIGNING_IDENTITY` to the full certificate name, and supply `APPLE_TEAM_ID`, `APPLE_API_KEY_ID` and `APPLE_API_ISSUER_ID`.
3. Create a pipeline from the existing YAML. Authorize only that release pipeline for the variable group and both files. Configure branch checks for `refs/heads/main` and require approval on the protected resources before running. Azure can load credentials before the first script starts.
4. Run manually from `main`. For `certificateFile` and `apiKeyFile`, enter the corresponding Secure File names or IDs. Azure resolves these inputs before the job starts. Never put passwords or key contents in run parameters.
5. Download the ZIP from the `macOS` pipeline artifact. This doesn't create a GitHub Release.

The certificate task uses a temporary keychain. The secure file task removes its downloaded key when the job finishes. Neither file belongs in Git.

## Local alternative: set up signing once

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
