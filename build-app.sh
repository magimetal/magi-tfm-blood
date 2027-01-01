#!/bin/sh
set -eu
cd "$(dirname "$0")"

if [ "$(uname -s)-$(uname -m)" != Darwin-arm64 ]; then
    echo 'Build this app on an Apple Silicon Mac.' >&2
    exit 1
fi

if [ "$#" -gt 1 ]; then
    echo 'Usage: ./build-app.sh [OUTPUT_DIRECTORY]' >&2
    exit 2
fi

plist=native/Info.plist
name=$(plutil -extract CFBundleExecutable raw -o - "$plist")
minimum=$(plutil -extract LSMinimumSystemVersion raw -o - "$plist")
icon=$(plutil -extract CFBundleIconFile raw -o - "$plist")
destination=${1:-dist}
mkdir -p "$destination"
stage=$(mktemp -d "$destination/.bundle.XXXXXX")
trap 'rm -rf "$stage"' EXIT
bundle="$stage/$name.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources/Blood"
cp "$plist" "$bundle/Contents/Info.plist"
cp "native/$icon" "$bundle/Contents/Resources/$icon"
cp LICENSE "$bundle/Contents/Resources/LICENSE.txt"
cp licenses/blood/LICENSE licenses/blood/THIRD-PARTY-NOTICES.md \
   licenses/blood/UNICODE-LICENSE.txt "$bundle/Contents/Resources/Blood/"

MACOSX_DEPLOYMENT_TARGET="$minimum" blood build --opt z -o "$bundle/Contents/MacOS/$name"
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"

rm -rf "$destination/$name.app"
mv "$bundle" "$destination/"
printf 'Built %s/%s.app\n' "$destination" "$name"
