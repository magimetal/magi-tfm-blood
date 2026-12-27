# Three-Finger Middle (Blood)

Three-Finger Middle turns a three-finger trackpad tap into a middle-click at the pointer. It runs in the macOS menu bar without a Dock icon or window. It starts disabled and remembers the toggle across launches.

## Install

Requires an Apple Silicon Mac with macOS 15 or later. Unzip the release archive, move `ThreeFingerMiddleBlood.app` to Applications, and open it.

1. Open the hand icon in the menu bar and select **Grant Accessibility Permission…**.
2. Allow **Three-Finger Middle (Blood)** in **System Settings → Privacy & Security → Accessibility**.
3. Reopen the menu and select **Three-Finger Tap → Middle Click**. The same item turns detection off.

If you're replacing the [Swift version](https://github.com/magimetal/three-finger-middle), quit it first so both apps don't post a click for the same tap. If macOS also handles your tap, check for a conflicting three-finger gesture in Trackpad or Accessibility settings.

## Build from source

Install Blood 0.0.22 and the Xcode Command Line Tools.

```sh
./build-app.sh
open dist/ThreeFingerMiddleBlood.app
```

This build is signed for local use. For a distributable ZIP, see [Releasing](docs/releasing.md).

## Development

Blood owns the gesture detector in `src/gesture.blood`. The Objective-C bridge in `native/macos.m` reads the default trackpad, hosts the menu, and posts the middle-click. It uses Apple's private MultitouchSupport framework, which can change in macOS updates.

```sh
blood test
blood check
blood lint
```

To test on a trackpad, enable the app and three-finger tap a browser link. The link should open in a new tab. Try a three-finger swipe, then turn the toggle off and repeat the tap. Neither should emit a middle-click.

Licensed under the [MIT License](LICENSE).
