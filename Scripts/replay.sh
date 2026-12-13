#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/replay
baseline="${1:-build/Cmdless-0.5.4-source.zip}"
# Use only the two local engine source files from a trusted prior build.
for file in Engine Rules; do
    unzip -p "$baseline" "Sources/$file.swift" > "build/replay/$file.swift"
done
for variant in prior current; do
    src=Sources
    if [[ "$variant" == prior ]]; then src=build/replay; fi
    layout=()
    if [[ "$variant" == current ]]; then layout=(Sources/KeyLayout.swift); fi
    swiftc -O -module-cache-path build/cache "$src/Engine.swift" "$src/Rules.swift" ${layout[@]+"${layout[@]}"} Tests/Replay.swift -o "build/replay/$variant"
    "build/replay/$variant" > "build/replay/$variant.txt"
done
cmp build/replay/prior.txt build/replay/current.txt
echo "Matched $(wc -l < build/replay/current.txt | tr -d ' ') synthetic event decisions"

build/replay/prior - build/replay/old.json
build/replay/current build/replay/old.json build/replay/edited.json
build/replay/prior build/replay/edited.json build/replay/rollback.json
cmp build/replay/edited.json build/replay/rollback.json
echo "Version 2 settings survived upgrade, edit and rollback"
