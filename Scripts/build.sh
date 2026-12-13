#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
preview=$(plutil -extract CmdlessPreview raw Info.plist 2>/dev/null || true)
if [[ "$preview" =~ ^[0-9]+$ ]]; then version="$version-preview.$preview"; fi
app="${OUTPUT_DIR:-build/$version}/Cmdless.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/Cmdless.iconset
swiftc -module-cache-path build/cache -O -whole-module-optimization -target "$(uname -m)-apple-macos13.0" Sources/*.swift -o "$app/Contents/MacOS/Cmdless"
if [[ ! -f build/Cmdless.iconset/icon_256x256.png || ! -f "$app/Contents/Resources/Cmdless.icns" || Scripts/Icon.swift -nt "$app/Contents/Resources/Cmdless.icns" ]]; then
swiftc -module-cache-path build/cache Scripts/Icon.swift -o build/icon
build/icon
iconutil -c icns build/Cmdless.iconset -o "$app/Contents/Resources/Cmdless.icns"
fi
cp build/Cmdless.iconset/icon_256x256.png "$app/Contents/Resources/CmdlessKey.png"
cp Info.plist "$app/Contents/"
cp LICENSE README.md "$app/Contents/Resources/"
mkdir -p "$app/Contents/Resources/docs"
cp docs/*.md docs/Cmdless.png "$app/Contents/Resources/docs/"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if [[ "${SKIP_ZIP:-0}" != 1 ]]; then
    ditto --norsrc -c -k --keepParent "$app" "build/Cmdless-$version-$(uname -m).zip"
fi
