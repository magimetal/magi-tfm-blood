# magi-tfm-blood agent guide

macOS menu bar app. No Dock icon or window. Keep gesture recognition in `src/gesture.blood`, the C ABI in `src/main.blood`, and macOS APIs in `native/macos.m`.

## Verify

```sh
blood test
blood check
blood lint
./build-app.sh
git diff --check
```

After input or menu changes, test on a trackpad. A quick three-finger tap on a browser link should open one new tab. A swipe or a tap while disabled should open none.

## Rules checks cannot enforce

- Fire once on full release. After rejecting a gesture, wait for all fingers to lift. Add regression cases in `src/gesture_tests.blood`.
- Copy contact data before the callback returns. Keep detector state and clicks on the main thread. Discard queued frames from earlier tracking sessions.
- Preserve `LSUIElement`, the bundle ID and the saved toggle key. Start disabled on first launch.
- Keep credentials out of Git and logs. Follow [the release guide](docs/releasing.md) only when asked to sign or publish.
