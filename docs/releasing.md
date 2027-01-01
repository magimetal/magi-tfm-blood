# Releasing Three-Finger Middle

Use Azure Pipelines for the signed release. The local signing instructions below are an alternative. Neither method publishes to GitHub automatically.

## Prepare a version

1. In [native/Info.plist](../native/Info.plist), set `CFBundleShortVersionString` and increment `CFBundleVersion`. Keep the bundle identifier unchanged.
2. Update the [changelog](../CHANGELOG.md). Run the [verification steps](../AGENTS.md#verify) and merge the reviewed changes into `main`.
3. From a clean, up-to-date `main`, create and push the matching tag:

```sh
version=$(plutil -extract CFBundleShortVersionString raw -o - native/Info.plist)
git tag -a "v$version" -m "Three-Finger Middle (Blood) v$version"
git push origin "refs/tags/v$version"
```

Never move a published tag. The pipeline runs from `main` and compares `src/`, `native/`, `package.blood`, `build-app.sh`, `LICENSE` and `licenses/` against the tag. Release tooling can change independently, as it did for v0.1.0.

## Run the Azure pipeline

1. Open `magi-tfm-blood-release` in Azure Pipelines. Select **Run pipeline** and choose `main`.
2. Enter the **Secure File names or IDs** for both parameters. Azure checks these references before the job can read the variable group. Don't enter literal macros such as `$(APPLE_CERTIFICATE_FILE)`, passwords or key contents.

   | Run parameter | Filename source in `Teragon-Apple-Distribution` |
   | --- | --- |
   | `certificateFile` | `APPLE_CERTIFICATE_FILE` — Developer ID Application certificate and private key (.p12) |
   | `apiKeyFile` | `APPLE_API_KEY_FILE` — App Store Connect team key (.p8) |

3. Run the job. It checks the tagged sources, runs the Blood checks, signs the app, submits it to Apple and staples the notarization ticket. It verifies the app after extracting the final ZIP.
4. Download the `macOS` artifact. If Azure wraps it in another ZIP, extract the outer archive only. Keep `ThreeFingerMiddleBlood-<version>-macos-arm64.zip` intact for publication.

### Agent and permissions

- [azure-pipelines.yml](../azure-pipelines.yml) uses the `k8s-mac` pool. The trusted Apple Silicon agent needs macOS 15+ and Xcode Command Line Tools with Apple Clang 17+. [tools/setup-blood.sh](../tools/setup-blood.sh) reuses Blood 0.0.30 or verifies the pinned SHA-256 before extracting a temporary copy. When you change the pin, copy `LICENSE`, `THIRD-PARTY-NOTICES.md` and `UNICODE-LICENSE.txt` into [`licenses/blood/`](../licenses/blood/) from the verified archive. The app bundle includes the full set in `Contents/Resources/Blood/` for the linked Blood runtime. The upstream notices also cover toolchain components the app does not use.
- Authorize this pipeline individually for the GitHub connection, agent pool, variable group and both Secure Files. Keep open access off. Configure branch checks for `refs/heads/main` and require approval on protected resources. Azure can load credentials before the first script runs.
- Keep `APPLE_CERTIFICATE_PASSWORD` secret. Set `APPLE_SIGNING_IDENTITY` to the full certificate name and supply `APPLE_TEAM_ID`, `APPLE_API_KEY_ID` and `APPLE_API_ISSUER_ID`. The certificate task uses a temporary keychain. The Secure File task removes its downloaded key when the job ends.

## Local signing alternative

Use a clean checkout of the release tag. Install the Developer ID Application certificate and private key on the release Mac. Save your notarization credentials in Keychain once, entering them at the prompts:

```sh
xcrun notarytool store-credentials tfm-notary
```

Substitute your exact signing identity below. This command submits the app to Apple and writes the verified ZIP to `dist/` on success.

```sh
DEVELOPER_ID_APPLICATION="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=tfm-notary ./release-app.sh
```

For a failed submission, use `xcrun notarytool log SUBMISSION_ID --keychain-profile tfm-notary` to read Apple's report.

## Test and publish

1. On a second Apple Silicon Mac, unzip a copy and open the app from Applications. Confirm that Gatekeeper accepts it without an override. Follow the [first-run instructions](../README.md#install-and-enable) and test the toggle. On upgrade, check the saved toggle and Accessibility permission.
2. Create a [GitHub release](https://github.com/magimetal/magi-tfm-blood/releases) using the existing tag. Attach the original verified app ZIP, not the Azure wrapper or an ad hoc build. Include installation steps and the SHA-256. If you used Azure, place the downloaded app ZIP in `dist/` in a checkout of the release tag. From the root of the release tag checkout, run:

   ```sh
   version=$(plutil -extract CFBundleShortVersionString raw -o - native/Info.plist)
   shasum -a 256 "dist/ThreeFingerMiddleBlood-$version-macos-arm64.zip"
   ```

3. Download the published asset and compare it with the tested ZIP using `cmp`. A successful comparison produces no output.

## Regenerate the Finder icon

The app bundle uses the checked-in `native/AppIcon.icns`. To rebuild it from the drawing source:

```sh
swift tools/draw-icon.swift dist/AppIcon.iconset
iconutil -c icns -o native/AppIcon.icns dist/AppIcon.iconset
```
