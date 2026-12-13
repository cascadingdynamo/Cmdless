#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
swiftc -O -whole-module-optimization -module-cache-path build/cache -target "$(uname -m)-apple-macos13.0" \
  -DRENDER Sources/*.swift Tests/SettingsCycles.swift -o build/settings-cycles
build/settings-cycles "${1:-0.5}"
