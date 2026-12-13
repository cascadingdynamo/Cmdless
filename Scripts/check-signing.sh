#!/bin/bash
# Check both directions so that replacing the app or rolling back keeps identity.
set -euo pipefail
if [ "$#" != 2 ]; then echo "Usage: $0 previous.app candidate.app" >&2; exit 2; fi
requirement() {
    local rule
    rule=$(codesign -d -r- "$1" 2>&1 | sed -n 's/^#* *designated => //p')
    test -n "$rule" || { echo "Missing designated requirement for $1" >&2; return 1; }
    printf '%s' "$rule"
}
for app in "$@"; do codesign --verify --strict "$app"; done
prior=$(requirement "$1")
next=$(requirement "$2")
codesign --verify --strict -R "=$prior" "$2"
codesign --verify --strict -R "=$next" "$1"
echo "Mutually compatible code signing requirements"
