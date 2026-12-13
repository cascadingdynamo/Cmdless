#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
swiftc -module-cache-path build/cache Sources/Engine.swift Tests/Prototype.swift -o build/prototype
build/prototype
swiftc -module-cache-path build/cache -O Sources/Engine.swift Sources/Rules.swift Sources/KeyLayout.swift Sources/Updates.swift Tests/Tests.swift -o build/tests
build/tests
swiftc -module-cache-path build/cache Sources/Engine.swift Sources/Rules.swift Sources/KeyLayout.swift Sources/Context.swift Sources/Monitor.swift Tests/PauseWatchdog.swift -o build/watchdog
build/watchdog
swiftc -module-cache-path build/cache Sources/{Engine,KeyLayout,Rules}.swift Tests/Layouts.swift -o build/layout-tests
build/layout-tests
