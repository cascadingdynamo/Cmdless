#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
swiftc -module-cache-path build/cache -O -whole-module-optimization -DBENCHMARK \
    Sources/{Engine,Rules,KeyLayout,Context,Monitor}.swift Tests/Callback.swift -o build/callback
build/callback
