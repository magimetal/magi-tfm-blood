# Three-Finger Middle (Blood)

Tap a trackpad with three fingers to middle-click at the pointer. For example, tap a browser link to open it in a new tab. The app lives in the menu bar, with no Dock icon or window.

**[Download the latest release](https://github.com/magimetal/magi-tfm-blood/releases/latest)** · Apple Silicon · macOS 15 or later

## Install and enable

1. Under **Assets**, download the ZIP ending in `-macos-arm64.zip`, not the source code. The app is signed and notarized.
2. Unzip it, move `ThreeFingerMiddleBlood.app` to Applications, and open it.
3. Click the hand icon in the menu bar and choose **Grant Accessibility Permission…**.
4. Allow **Three-Finger Middle (Blood)** in **System Settings → Privacy & Security → Accessibility**. The app needs this permission to send middle-clicks.
5. Reopen the hand menu and select **Three-Finger Tap → Middle Click**. The status should read **Enabled**.

The toggle starts off and remembers your choice across launches. Select it again to stop tracking.

## Open at login

Choose **Open at Login** from the hand menu to start the app whenever you sign in to your Mac. If macOS asks for approval, allow the app in **System Settings → General → Login Items & Extensions**.

This option starts off. Select it again to turn it off without changing the three-finger tap setting.

## Troubleshooting

- **Two clicks per tap:** Quit the [Swift version](https://github.com/magimetal/three-finger-middle) or any other utility that maps the same gesture.
- **A tap also triggers a macOS action:** Check Trackpad and Accessibility settings for another three-finger gesture.
- **Trackpad unavailable:** Check the default trackpad connection, then reopen the menu to retry. The app uses Apple's private MultitouchSupport framework, which can change in macOS updates.

## Build from source

Install [Blood 0.0.30](https://github.com/anomalyco/blood/releases/tag/v0.0.30) and Xcode Command Line Tools with Apple Clang 17+ (or use upstream Clang 18+ via `BLOOD_CC`). From the repository root:

```sh
blood test
blood check
blood lint
./build-app.sh
open dist/ThreeFingerMiddleBlood.app
```

For a trusted older checkout, select its pinned toolchain explicitly with `BLOOD_TOOLCHAIN`. The local build uses an ad hoc signature. Quit any installed copy before testing. Blood handles gestures in [src/gesture.blood](src/gesture.blood). The [Objective-C bridge](native/macos.m) reads the trackpad, hosts the menu, and posts clicks.

[Changelog](CHANGELOG.md) · [Release guide](docs/releasing.md) · [MIT License](LICENSE)
