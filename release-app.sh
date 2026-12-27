#!/bin/sh
set -eu
cd "$(dirname "$0")"

if [ "$#" -ne 0 ]; then
    echo 'Usage: DEVELOPER_ID_APPLICATION="Developer ID Application: …" NOTARY_PROFILE=… ./release-app.sh' >&2
    exit 2
fi
: "${DEVELOPER_ID_APPLICATION:?Set DEVELOPER_ID_APPLICATION to your Developer ID Application identity}"
if [ -n "${NOTARY_KEY_PATH:-}" ]; then
    : "${APPLE_API_KEY_ID:?Set APPLE_API_KEY_ID}"
    : "${APPLE_API_ISSUER_ID:?Set APPLE_API_ISSUER_ID}"
    if [ ! -s "$NOTARY_KEY_PATH" ] || [ ! -r "$NOTARY_KEY_PATH" ]; then
        echo 'The notarization API key is missing or unreadable.' >&2
        exit 1
    fi
    set -- --key "$NOTARY_KEY_PATH" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER_ID"
else
    : "${NOTARY_PROFILE:?Set NOTARY_PROFILE to your notarytool Keychain profile}"
    set -- --keychain-profile "$NOTARY_PROFILE"
fi

plist=native/Info.plist
name=$(plutil -extract CFBundleExecutable raw -o - "$plist")
version=$(plutil -extract CFBundleShortVersionString raw -o - "$plist")
archive="$name-$version-macos-arm64.zip"
mkdir -p dist
stage=$(mktemp -d dist/.release.XXXXXX)
trap 'rm -rf "$stage"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
bundle="$stage/$name.app"

./build-app.sh "$stage"
sign_app() {
    if [ -n "${SIGNING_KEYCHAIN:-}" ]; then
        set -- --keychain "$SIGNING_KEYCHAIN"
    fi
    codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID_APPLICATION" "$@" "$bundle"
}
sign_app
requirement='anchor apple generic and certificate leaf[field.1.2.840.113635.100.6.1.13] exists'
codesign --verify --strict -R="$requirement" "$bundle"

# ZIP uploads are supported, but only the app inside can be stapled.
ditto -c -k --sequesterRsrc --keepParent "$bundle" "$stage/upload.zip"
notary_exit=0
xcrun notarytool submit "$stage/upload.zip" "$@" \
    --wait --timeout 30m --output-format json > "$stage/notary.json" || notary_exit=$?
status=$(plutil -extract status raw -o - "$stage/notary.json" 2>/dev/null || :)
if [ "$notary_exit" -ne 0 ] || [ "$status" != Accepted ]; then
    echo 'Apple notarization did not report Accepted. No new release ZIP was created.' >&2
    cat "$stage/notary.json" >&2
    exit 1
fi

xcrun stapler staple "$bundle"
ditto -c -k --sequesterRsrc --keepParent "$bundle" "$stage/$archive"

# Verify the artifact users will unzip, not just the staged app.
ditto -x -k "$stage/$archive" "$stage/extracted"
extracted="$stage/extracted/$name.app"
codesign --verify --strict -R="$requirement" "$extracted"
xcrun stapler validate "$extracted"
syspolicy_check distribution "$extracted"

mv -f "$stage/$archive" "dist/$archive"
printf 'Built dist/%s\n' "$archive"
