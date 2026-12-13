#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
plutil -lint Info.plist
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
if /usr/libexec/PlistBuddy -c 'Print :CmdlessPreview' Info.plist >/dev/null 2>&1; then
    preview=$(plutil -extract CmdlessPreview raw Info.plist)
    [[ "$preview" =~ ^[1-9][0-9]*$ ]]
    version="$version-preview.$preview"
fi
zip="build/Cmdless-$version-$(uname -m).zip"
unzip -tq "$zip"
scratch=$(mktemp -d build/verify.XXXXXXXX)
trap 'rm -rf "$scratch"' EXIT
ditto -x -k "$zip" "$scratch"
app="$scratch/Cmdless.app"
codesign --verify --strict --verbose "$app"
cmp Info.plist "$app/Contents/Info.plist"
cmp "build/$version/Cmdless.app/Contents/MacOS/Cmdless" "$app/Contents/MacOS/Cmdless"
test -x "$app/Contents/MacOS/Cmdless"
for file in LICENSE README.md docs/*.md docs/Cmdless.png; do
    cmp "$file" "$app/Contents/Resources/$file"
done
for file in Cmdless.icns CmdlessKey.png; do
    test -s "$app/Contents/Resources/$file"
done
shasum -a 256 "$zip"
