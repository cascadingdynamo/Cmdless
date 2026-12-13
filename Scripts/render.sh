#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/Cmdless.iconset
swiftc -module-cache-path build/cache Scripts/Icon.swift -o build/icon
build/icon
cp build/Cmdless.iconset/icon_256x256.png build/CmdlessKey.png
swiftc -module-cache-path build/cache -target "$(uname -m)-apple-macos13.0" -DRENDER Sources/*.swift Tests/Render.swift -o build/render
build/render -AppleShowScrollBars Always
build/render -AppleShowScrollBars WhenScrolling
